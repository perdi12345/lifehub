import * as path from "node:path";
import * as cdk from "aws-cdk-lib";
import * as acm from "aws-cdk-lib/aws-certificatemanager";
import * as cloudfront from "aws-cdk-lib/aws-cloudfront";
import * as origins from "aws-cdk-lib/aws-cloudfront-origins";
import * as route53 from "aws-cdk-lib/aws-route53";
import * as route53Targets from "aws-cdk-lib/aws-route53-targets";
import * as s3 from "aws-cdk-lib/aws-s3";
import * as s3deploy from "aws-cdk-lib/aws-s3-deployment";
import * as wafv2 from "aws-cdk-lib/aws-wafv2";
import * as pricingplanmanager from "aws-cdk-lib/aws-pricingplanmanager";
import { Construct } from "constructs";

interface EdgeStackProps extends cdk.StackProps {
  apiEndpoint: string;
  originSecret: string;
  useCloudFrontFreePlan: boolean;
  customDomainName?: string;
  certificateArn?: string;
}

export class EdgeStack extends cdk.Stack {
  public readonly distribution: cloudfront.Distribution;

  constructor(scope: Construct, id: string, props: EdgeStackProps) {
    super(scope, id, props);

    cdk.Tags.of(this).add("Project", "LifeHub");
    cdk.Tags.of(this).add("Environment", "production");

    const webAcl = props.useCloudFrontFreePlan ? new wafv2.CfnWebACL(this, "WebAcl", {
      name: "lifehub-cloudfront",
      description: "Managed baseline and rate controls for LifeHub",
      scope: "CLOUDFRONT",
      defaultAction: { allow: {} },
      visibilityConfig: {
        cloudWatchMetricsEnabled: true,
        metricName: "lifehub-cloudfront",
        sampledRequestsEnabled: true,
      },
      rules: [
        {
          name: "AmazonIpReputation",
          priority: 0,
          overrideAction: { none: {} },
          statement: {
            managedRuleGroupStatement: {
              name: "AWSManagedRulesAmazonIpReputationList",
              vendorName: "AWS",
            },
          },
          visibilityConfig: {
            cloudWatchMetricsEnabled: true,
            metricName: "lifehub-ip-reputation",
            sampledRequestsEnabled: true,
          },
        },
        {
          name: "CommonRuleSet",
          priority: 1,
          overrideAction: { none: {} },
          statement: {
            managedRuleGroupStatement: {
              name: "AWSManagedRulesCommonRuleSet",
              vendorName: "AWS",
            },
          },
          visibilityConfig: {
            cloudWatchMetricsEnabled: true,
            metricName: "lifehub-common-rules",
            sampledRequestsEnabled: true,
          },
        },
        {
          name: "LoginRateLimit",
          priority: 2,
          action: { block: {} },
          statement: {
            rateBasedStatement: {
              limit: 30,
              aggregateKeyType: "IP",
              evaluationWindowSec: 300,
              scopeDownStatement: {
                byteMatchStatement: {
                  fieldToMatch: { uriPath: {} },
                  positionalConstraint: "EXACTLY",
                  searchString: "/api/v1/auth/sign_in",
                  textTransformations: [{ priority: 0, type: "NONE" }],
                },
              },
            },
          },
          visibilityConfig: {
            cloudWatchMetricsEnabled: true,
            metricName: "lifehub-login-rate-limit",
            sampledRequestsEnabled: true,
          },
        },
        {
          name: "UploadStartRateLimit",
          priority: 3,
          action: { block: {} },
          statement: {
            rateBasedStatement: {
              limit: 10,
              aggregateKeyType: "IP",
              evaluationWindowSec: 300,
              scopeDownStatement: {
                byteMatchStatement: {
                  fieldToMatch: { uriPath: {} },
                  positionalConstraint: "EXACTLY",
                  searchString: "/api/v1/files/direct_upload",
                  textTransformations: [{ priority: 0, type: "NONE" }],
                },
              },
            },
          },
          visibilityConfig: {
            cloudWatchMetricsEnabled: true,
            metricName: "lifehub-upload-rate-limit",
            sampledRequestsEnabled: true,
          },
        },
        {
          name: "ApiRateLimit",
          priority: 4,
          action: { block: {} },
          statement: {
            rateBasedStatement: {
              limit: 300,
              aggregateKeyType: "IP",
              evaluationWindowSec: 300,
              scopeDownStatement: {
                byteMatchStatement: {
                  fieldToMatch: { uriPath: {} },
                  positionalConstraint: "STARTS_WITH",
                  searchString: "/api/",
                  textTransformations: [{ priority: 0, type: "NONE" }],
                },
              },
            },
          },
          visibilityConfig: {
            cloudWatchMetricsEnabled: true,
            metricName: "lifehub-api-rate-limit",
            sampledRequestsEnabled: true,
          },
        },
      ],
    }) : undefined;

    const frontendBucket = new s3.Bucket(this, "FrontendBucket", {
      bucketName: `lifehub-web-${cdk.Stack.of(this).account}-${cdk.Stack.of(this).region}`,
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      enforceSSL: true,
      encryption: s3.BucketEncryption.S3_MANAGED,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
    });

    const staticPathFunction = new cloudfront.Function(this, "StaticPathFunction", {
      functionName: "lifehub-static-paths",
      code: cloudfront.FunctionCode.fromInline(`function handler(event) {
  var request = event.request;
  var uri = request.uri;
  if (uri === "/") {
    request.uri = "/index.html";
  } else if (uri.endsWith("/")) {
    request.uri = uri + "index.html";
  } else if (!uri.split("/").pop().includes(".")) {
    request.uri = uri + "/index.html";
  }
  return request;
}`),
    });

    const apiDomain = cdk.Fn.select(2, cdk.Fn.split("/", props.apiEndpoint));
    const apiOrigin = new origins.HttpOrigin(apiDomain, {
      protocolPolicy: cloudfront.OriginProtocolPolicy.HTTPS_ONLY,
      customHeaders: { "X-Lifehub-Origin": props.originSecret },
    });

    this.distribution = new cloudfront.Distribution(this, "Distribution", {
      comment: "LifeHub static frontend and Rails API",
      defaultRootObject: "index.html",
      ...(props.customDomainName && props.certificateArn
        ? {
            domainNames: [props.customDomainName],
            certificate: acm.Certificate.fromCertificateArn(this, "ViewerCertificate", props.certificateArn),
          }
        : {}),
      ...(webAcl ? { webAclId: webAcl.attrArn } : {}),
      defaultBehavior: {
        origin: origins.S3BucketOrigin.withOriginAccessControl(frontendBucket),
        viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
        cachePolicy: cloudfront.CachePolicy.CACHING_OPTIMIZED,
        functionAssociations: [
          { function: staticPathFunction, eventType: cloudfront.FunctionEventType.VIEWER_REQUEST },
        ],
      },
      additionalBehaviors: {
        "api/*": {
          origin: apiOrigin,
          viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.HTTPS_ONLY,
          allowedMethods: cloudfront.AllowedMethods.ALLOW_ALL,
          cachedMethods: cloudfront.CachedMethods.CACHE_GET_HEAD_OPTIONS,
          cachePolicy: cloudfront.CachePolicy.CACHING_DISABLED,
          originRequestPolicy: cloudfront.OriginRequestPolicy.ALL_VIEWER_EXCEPT_HOST_HEADER,
        },
      },
      errorResponses: [
        { httpStatus: 403, responseHttpStatus: 404, responsePagePath: "/404.html", ttl: cdk.Duration.seconds(0) },
        { httpStatus: 404, responseHttpStatus: 404, responsePagePath: "/404.html", ttl: cdk.Duration.seconds(0) },
      ],
    });

    new s3deploy.BucketDeployment(this, "DeployFrontend", {
      sources: [s3deploy.Source.asset(path.resolve(process.cwd(), "../frontend/out"))],
      destinationBucket: frontendBucket,
      distribution: this.distribution,
      distributionPaths: ["/*"],
      prune: true,
    });

    if (webAcl) {
      new pricingplanmanager.CfnSubscription(this, "CloudFrontFreePlan", {
        planFamily: "CloudFront",
        planTier: "FREE",
        usageLevel: "DEFAULT",
        resourceArns: [this.distribution.distributionArn, webAcl.attrArn],
      });
    }

    new cdk.CfnOutput(this, "DistributionDomain", { value: this.distribution.domainName });
    new cdk.CfnOutput(this, "FrontendBucketName", { value: frontendBucket.bucketName });

    if (props.customDomainName) {
      const hostedZone = new route53.PublicHostedZone(this, "CustomDomainHostedZone", {
        zoneName: props.customDomainName,
      });

      new route53.ARecord(this, "CustomDomainAliasA", {
        zone: hostedZone,
        target: route53.RecordTarget.fromAlias(new route53Targets.CloudFrontTarget(this.distribution)),
      });

      new route53.AaaaRecord(this, "CustomDomainAliasAaaa", {
        zone: hostedZone,
        target: route53.RecordTarget.fromAlias(new route53Targets.CloudFrontTarget(this.distribution)),
      });

      new cdk.CfnOutput(this, "CustomDomainNameServers", {
        value: cdk.Fn.join(",", hostedZone.hostedZoneNameServers ?? []),
        description: "Set these name servers at the domain registrar after copying existing DNS records.",
      });
    }
  }
}
