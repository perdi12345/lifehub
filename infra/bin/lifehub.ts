import * as cdk from "aws-cdk-lib";
import { CoreStack } from "../lib/core-stack";
import { EdgeStack } from "../lib/edge-stack";

const app = new cdk.App();
const account = process.env.CDK_DEFAULT_ACCOUNT;
const originSecret = process.env.LIFEHUB_CLOUDFRONT_ORIGIN_SECRET;
const awsMode = process.env.LIFEHUB_AWS_MODE;
const coreRegion = process.env.LIFEHUB_AWS_REGION;
const useCloudFrontFreePlan = awsMode === "advanced" && process.env.LIFEHUB_CLOUDFRONT_FREE_PLAN === "true";

if (!account) {
  throw new Error("CDK_DEFAULT_ACCOUNT is missing. Configure AWS credentials and run cdk bootstrap first.");
}

if (!originSecret || originSecret.length < 32) {
  throw new Error("Set LIFEHUB_CLOUDFRONT_ORIGIN_SECRET to a stable random value of at least 32 characters.");
}

if (awsMode !== "single-region" && awsMode !== "advanced") {
  throw new Error("LIFEHUB_AWS_MODE must be single-region or advanced.");
}

if (!coreRegion) {
  throw new Error("Set LIFEHUB_AWS_REGION to the project home Region (single-region) or deployment Region (advanced).");
}

if (awsMode === "single-region" && process.env.LIFEHUB_CLOUDFRONT_FREE_PLAN === "true") {
  throw new Error("CloudFront Free flat-rate/WAF requires the advanced multi-Region mode.");
}

const edgeRegion = awsMode === "single-region" ? coreRegion : "us-east-1";
const crossRegionReferences = awsMode === "advanced";

const core = new CoreStack(app, "LifeHubCore", {
  env: { account, region: coreRegion },
  originSecret,
  crossRegionReferences,
});

const edge = new EdgeStack(app, "LifeHubEdge", {
  env: { account, region: edgeRegion },
  apiEndpoint: core.apiEndpoint,
  originSecret,
  useCloudFrontFreePlan,
  crossRegionReferences,
});
edge.addDependency(core);

new cdk.CfnOutput(edge, "LifeHubUrl", {
  value: `https://${edge.distribution.domainName}`,
  description: "LifeHub CloudFront URL",
});
