import * as path from "node:path";
import * as cdk from "aws-cdk-lib";
import * as apigatewayv2 from "aws-cdk-lib/aws-apigatewayv2";
import * as integrations from "aws-cdk-lib/aws-apigatewayv2-integrations";
import * as dynamodb from "aws-cdk-lib/aws-dynamodb";
import * as ec2 from "aws-cdk-lib/aws-ec2";
import * as ecrassets from "aws-cdk-lib/aws-ecr-assets";
import * as lambda from "aws-cdk-lib/aws-lambda";
import * as logs from "aws-cdk-lib/aws-logs";
import * as rds from "aws-cdk-lib/aws-rds";
import * as s3 from "aws-cdk-lib/aws-s3";
import * as secretsmanager from "aws-cdk-lib/aws-secretsmanager";
import { Construct } from "constructs";

interface CoreStackProps extends cdk.StackProps {
  originSecret: string;
}

export class CoreStack extends cdk.Stack {
  public readonly apiEndpoint: string;

  constructor(scope: Construct, id: string, props: CoreStackProps) {
    super(scope, id, props);

    cdk.Tags.of(this).add("Project", "LifeHub");
    cdk.Tags.of(this).add("Environment", "production");

    const vpc = new ec2.Vpc(this, "Vpc", {
      // Aurora Express moves the cluster into its DB subnet group after creation.
      // It needs a subnet in every AZ in the Region for that move to complete.
      maxAzs: 3,
      natGateways: 0,
      subnetConfiguration: [{
        name: "Isolated",
        subnetType: ec2.SubnetType.PRIVATE_ISOLATED,
        cidrMask: 24,
      }],
    });
    vpc.addGatewayEndpoint("S3Endpoint", {
      service: ec2.GatewayVpcEndpointAwsService.S3,
    });
    vpc.addGatewayEndpoint("DynamoEndpoint", {
      service: ec2.GatewayVpcEndpointAwsService.DYNAMODB,
    });

    const databaseSecurityGroup = new ec2.SecurityGroup(this, "DatabaseSecurityGroup", {
      vpc,
      description: "PostgreSQL ingress only from the LifeHub Lambda",
      allowAllOutbound: false,
    });
    const lambdaSecurityGroup = new ec2.SecurityGroup(this, "LambdaSecurityGroup", {
      vpc,
      description: "LifeHub API and migration Lambdas",
      // Isolated subnets have no internet route. Egress is required for the S3/DynamoDB gateway endpoints.
      allowAllOutbound: true,
    });
    databaseSecurityGroup.addIngressRule(lambdaSecurityGroup, ec2.Port.tcp(5432), "Rails Lambda to Aurora");

    const databaseSubnetGroup = new rds.CfnDBSubnetGroup(this, "DatabaseSubnetGroup", {
      dbSubnetGroupDescription: "Private isolated subnets for LifeHub Aurora",
      subnetIds: vpc.isolatedSubnets.map((subnet) => subnet.subnetId),
      dbSubnetGroupName: "lifehub-production-db",
    });

    const databaseCredentials = new secretsmanager.Secret(this, "DatabaseCredentials", {
      secretName: "/lifehub/production/database",
      description: "LifeHub Aurora PostgreSQL master credentials",
      generateSecretString: {
        secretStringTemplate: JSON.stringify({ username: "lifehub" }),
        generateStringKey: "password",
        passwordLength: 40,
        excludeCharacters: "\"'`\\/@",
      },
    });
    databaseCredentials.applyRemovalPolicy(cdk.RemovalPolicy.RETAIN);

    const database = new rds.CfnDBCluster(this, "Database", {
      dbClusterIdentifier: "lifehub-production",
      engine: "aurora-postgresql",
      // AWS Free Plan requires Aurora PostgreSQL Express configuration.
      // Explicit VPC settings keep the DB private and reachable from the Lambdas.
      withExpressConfiguration: true,
      masterUsername: "lifehub",
      // MasterUserPassword selects password authentication. Leaving the optional
      // authentication-type property unset avoids sending "password" without a
      // password during CloudFormation updates to this existing cluster.
      masterUserPassword: databaseCredentials.secretValueFromJson("password").unsafeUnwrap(),
      dbSubnetGroupName: databaseSubnetGroup.ref,
      vpcSecurityGroupIds: [databaseSecurityGroup.securityGroupId],
      serverlessV2ScalingConfiguration: {
        minCapacity: 0,
        maxCapacity: 1,
        secondsUntilAutoPause: 10800,
      },
      // AWS Free Plan project accounts limit Aurora backup retention to one day.
      backupRetentionPeriod: 1,
      deletionProtection: true,
      copyTagsToSnapshot: true,
    });
    // These CloudFormation properties are newer than the installed CDK L1 types.
    database.addPropertyOverride("EnableVPCNetworking", true);
    database.addPropertyOverride("EnableInternetAccessGateway", false);
    database.addDependency(databaseSubnetGroup);
    database.applyRemovalPolicy(cdk.RemovalPolicy.RETAIN);

    const fileBucket = new s3.Bucket(this, "FilesBucket", {
      bucketName: `lifehub-files-${cdk.Stack.of(this).account}-${cdk.Stack.of(this).region}`,
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      enforceSSL: true,
      encryption: s3.BucketEncryption.S3_MANAGED,
      versioned: false,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
      lifecycleRules: [{
        id: "ExpireAbandonedUploads",
        enabled: true,
        prefix: "pending/",
        expiration: cdk.Duration.days(1),
      }],
      cors: [{
        allowedOrigins: ["*"],
        allowedMethods: [s3.HttpMethods.POST],
        allowedHeaders: ["*"],
        exposedHeaders: ["ETag"],
        maxAge: 300,
      }],
    });

    const monthlyWindows = new dynamodb.Table(this, "MonthlyDbWindows", {
      tableName: "lifehub-monthly-db-windows",
      partitionKey: { name: "pk", type: dynamodb.AttributeType.STRING },
      sortKey: { name: "sk", type: dynamodb.AttributeType.STRING },
      billingMode: dynamodb.BillingMode.PAY_PER_REQUEST,
      timeToLiveAttribute: "expires_at",
      pointInTimeRecovery: false,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
    });

    const railsMasterKey = new cdk.CfnParameter(this, "RailsMasterKey", {
      type: "String",
      noEcho: true,
      description: "Rails master key for production credentials",
    });
    const deviseJwtSecret = new cdk.CfnParameter(this, "DeviseJwtSecret", {
      type: "String",
      noEcho: true,
      description: "Secret used to sign LifeHub JWTs",
    });
    const dbWindowLimit = new cdk.CfnParameter(this, "DbWindowLimit", {
      type: "Number",
      default: 1800,
      minValue: 1,
      description: "Monthly count of distinct 5-minute Aurora usage windows",
    });

    const httpApi = new apigatewayv2.HttpApi(this, "HttpApi", {
      apiName: "lifehub-production-api",
      createDefaultStage: false,
      corsPreflight: {
        allowOrigins: ["*"],
        allowHeaders: ["authorization", "content-type", "x-lifehub-origin"],
        allowMethods: [apigatewayv2.CorsHttpMethod.ANY],
        allowCredentials: false,
        maxAge: cdk.Duration.hours(1),
      },
    });
    const apiHost = cdk.Fn.select(2, cdk.Fn.split("/", httpApi.apiEndpoint));

    const railsEnvironment: Record<string, string> = {
      RAILS_ENV: "production",
      RAILS_MAX_THREADS: "1",
      RAILS_HOST: apiHost,
      RAILS_PROTOCOL: "https",
      FRONTEND_ORIGIN: "*",
      RAILS_MASTER_KEY: railsMasterKey.valueAsString,
      // The repository has no encrypted credentials file, so use this random value as Rails' production signing key too.
      SECRET_KEY_BASE: railsMasterKey.valueAsString,
      DEVISE_JWT_SECRET_KEY: deviseJwtSecret.valueAsString,
      DB_HOST: database.attrEndpointAddress,
      DB_PORT: "5432",
      DB_NAME: "lifehub_production",
      DB_USERNAME: "lifehub",
      DB_PASSWORD: databaseCredentials.secretValueFromJson("password").unsafeUnwrap(),
      DB_SSLMODE: "verify-full",
      DB_SSLROOTCERT: "/etc/ssl/certs/rds-global-bundle.pem",
      AWS_BUCKET: fileBucket.bucketName,
    };

    const apiLogGroup = new logs.LogGroup(this, "ApiLogs", {
      logGroupName: "/aws/lambda/lifehub-production-api",
      retention: logs.RetentionDays.ONE_WEEK,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
    });
    const lambdaImagePath = path.resolve(process.cwd(), "../backend");
    const apiFunction = new lambda.DockerImageFunction(this, "RailsApi", {
      functionName: "lifehub-production-api",
      code: lambda.DockerImageCode.fromImageAsset(lambdaImagePath, {
        file: "Dockerfile.lambda",
        platform: ecrassets.Platform.LINUX_ARM64,
      }),
      architecture: lambda.Architecture.ARM_64,
      memorySize: 1024,
      timeout: cdk.Duration.seconds(30),
      logGroup: apiLogGroup,
      vpc,
      vpcSubnets: { subnetType: ec2.SubnetType.PRIVATE_ISOLATED },
      securityGroups: [lambdaSecurityGroup],
      environment: {
        ...railsEnvironment,
        LIFEHUB_DB_WINDOW_TABLE: monthlyWindows.tableName,
        LIFEHUB_DB_WINDOW_LIMIT: dbWindowLimit.valueAsString,
        LIFEHUB_CLOUDFRONT_ORIGIN_SECRET: props.originSecret,
        ALLOW_USER_REGISTRATION: "true",
      },
    });
    monthlyWindows.grantReadWriteData(apiFunction);
    fileBucket.grantReadWrite(apiFunction);

    const migrationLogGroup = new logs.LogGroup(this, "MigrationLogs", {
      logGroupName: "/aws/lambda/lifehub-production-migrate",
      retention: logs.RetentionDays.ONE_WEEK,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
    });
    const migrationFunction = new lambda.DockerImageFunction(this, "RailsMigrate", {
      functionName: "lifehub-production-migrate",
      code: lambda.DockerImageCode.fromImageAsset(lambdaImagePath, {
        file: "Dockerfile.lambda",
        platform: ecrassets.Platform.LINUX_ARM64,
        cmd: ["lambda/migration_handler.MigrationHandler.handler"],
      }),
      architecture: lambda.Architecture.ARM_64,
      memorySize: 1024,
      timeout: cdk.Duration.minutes(15),
      logGroup: migrationLogGroup,
      vpc,
      vpcSubnets: { subnetType: ec2.SubnetType.PRIVATE_ISOLATED },
      securityGroups: [lambdaSecurityGroup],
      environment: railsEnvironment,
    });

    const integration = new integrations.HttpLambdaIntegration("RailsIntegration", apiFunction);
    httpApi.addRoutes({ path: "/{proxy+}", methods: [apigatewayv2.HttpMethod.ANY], integration });
    httpApi.addRoutes({ path: "/", methods: [apigatewayv2.HttpMethod.ANY], integration });

    const defaultStage = new apigatewayv2.CfnStage(this, "DefaultStage", {
      apiId: httpApi.apiId,
      stageName: "$default",
      autoDeploy: true,
      defaultRouteSettings: {
        throttlingRateLimit: 5,
        throttlingBurstLimit: 10,
      },
    });
    defaultStage.addDependency(httpApi.node.defaultChild as apigatewayv2.CfnApi);

    this.apiEndpoint = httpApi.apiEndpoint;

    new cdk.CfnOutput(this, "ApiEndpoint", {
      value: this.apiEndpoint,
      description: "HTTP API endpoint used as the CloudFront private origin",
    });
    new cdk.CfnOutput(this, "FileBucketName", { value: fileBucket.bucketName });
    new cdk.CfnOutput(this, "DbWindowTableName", { value: monthlyWindows.tableName });
    new cdk.CfnOutput(this, "MigrationFunctionName", { value: migrationFunction.functionName });
  }
}
