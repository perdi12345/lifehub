#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"

: "${RAILS_MASTER_KEY:?Set RAILS_MASTER_KEY before deploying}"
: "${DEVISE_JWT_SECRET_KEY:?Set DEVISE_JWT_SECRET_KEY before deploying}"

if ! command -v aws >/dev/null 2>&1 || ! command -v docker >/dev/null 2>&1; then
  echo "AWS CLI and Docker are required." >&2
  exit 1
fi

aws_mode="${LIFEHUB_AWS_MODE:-auto}"
if [[ "$aws_mode" == "auto" ]]; then
  if ! account_plan="$(aws freetier get-account-plan-state --region us-east-1 --query accountPlanType --output text)"; then
    echo "Could not identify the AWS account type. Set LIFEHUB_AWS_MODE=single-region for an AWS Settings project account, or advanced for a standard AWS account." >&2
    exit 1
  fi
  case "$account_plan" in
    FREE|PAID)
      aws_mode="single-region"
      echo "AWS project account (${account_plan}) detected; using one home Region without cross-Region references, CloudFront WAF, or flat-rate subscription."
      ;;
    *)
      echo "Unrecognized AWS account plan (received: ${account_plan}). Set LIFEHUB_AWS_MODE explicitly; no AWS resources were deployed." >&2
      exit 1
      ;;
  esac
fi

case "$aws_mode" in
  single-region)
    : "${LIFEHUB_AWS_REGION:?Set LIFEHUB_AWS_REGION to the Region shown in AWS Settings > Project > Overview > Additional Info}"
    core_region="$LIFEHUB_AWS_REGION"
    edge_region="$core_region"
    export LIFEHUB_CLOUDFRONT_FREE_PLAN=false
    ;;
  advanced)
    core_region="${LIFEHUB_AWS_REGION:-ap-northeast-1}"
    edge_region="us-east-1"
    if [[ "${LIFEHUB_CLOUDFRONT_FREE_PLAN:-false}" == "true" ]]; then
      if ! free_plan_count="$(aws pricing-plan-manager list-subscriptions \
        --region us-east-1 \
        --output json | node -e '
let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { input += chunk; });
process.stdin.on("end", () => {
  const subscriptions = JSON.parse(input).subscriptionSummaries ?? [];
  const count = subscriptions.filter((subscription) =>
    subscription.planFamily === "CloudFront" &&
    subscription.planTier === "FREE" &&
    subscription.status !== "CANCELLED" &&
    subscription.status !== "CANCELED").length;
  process.stdout.write(String(count));
});
')"; then
        echo "Unable to check CloudFront plan subscriptions. Grant pricingplanmanager:ListSubscriptions; no AWS resources were deployed." >&2
        exit 1
      fi
      if [[ "$free_plan_count" -ge 3 ]]; then
        echo "Three CloudFront Free plans already exist; unset LIFEHUB_CLOUDFRONT_FREE_PLAN to use pay-as-you-go without WAF." >&2
        exit 1
      fi
      echo "Advanced AWS account selected; CloudFront Free flat-rate plan and included WAF will be used."
    else
      echo "Advanced AWS account selected; CloudFront pay-as-you-go without WAF will be used."
    fi
    ;;
  *)
    echo "LIFEHUB_AWS_MODE must be auto, single-region, or advanced." >&2
    exit 1
    ;;
esac

export LIFEHUB_AWS_MODE="$aws_mode"
export LIFEHUB_AWS_REGION="$core_region"
echo "LifeHub regional resources: ${core_region}; CloudFront stack: ${edge_region}."

existing_engine_version="$(aws rds describe-db-clusters \
  --region "$core_region" \
  --query "DBClusters[?DBClusterIdentifier=='lifehub-production'] | [0].EngineVersion" \
  --output text)"
if [[ -n "$existing_engine_version" && "$existing_engine_version" != "None" ]]; then
  aurora_engine_version="$existing_engine_version"
  echo "Existing Aurora engine version ${aurora_engine_version} will be preserved."
else
  aurora_engine_version="$(aws rds describe-db-engine-versions \
    --engine aurora-postgresql \
    --region "$core_region" \
    --output json | node -e '
let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { input += chunk; });
process.stdin.on("end", () => {
  const versions = JSON.parse(input).DBEngineVersions
    .filter((version) => version.EngineVersion.startsWith("16.") &&
      version.ServerlessV2FeaturesSupport?.MinCapacity === 0 &&
      (!version.Status || version.Status === "available"))
    .map((version) => version.EngineVersion)
    .sort((a, b) => a.localeCompare(b, undefined, { numeric: true, sensitivity: "base" }));
  if (versions.length === 0) {
    console.error("No available Aurora PostgreSQL 16 engine version supports Serverless v2 auto-pause in the selected Region.");
    process.exitCode = 1;
    return;
  }
  process.stdout.write(versions[versions.length - 1]);
});
')"
  echo "Aurora PostgreSQL ${aurora_engine_version} selected (available in ${core_region} with 0 ACU auto-pause support)."
fi

db_window_limit="${LIFEHUB_DB_WINDOW_LIMIT:-1800}"
if ! [[ "$db_window_limit" =~ ^[1-9][0-9]*$ ]]; then
  echo "LIFEHUB_DB_WINDOW_LIMIT must be a positive integer." >&2
  exit 1
fi
if (( db_window_limit > 1800 )); then
  if [[ "${LIFEHUB_ALLOW_DB_WINDOW_LIMIT_ABOVE_DEFAULT:-false}" != "true" ]]; then
    echo "LIFEHUB_DB_WINDOW_LIMIT above 1800 requires LIFEHUB_ALLOW_DB_WINDOW_LIMIT_ABOVE_DEFAULT=true after configuring an AWS Spend limit." >&2
    exit 1
  fi
  echo "WARNING: LIFEHUB_DB_WINDOW_LIMIT=${db_window_limit} exceeds the conservative default. Confirm that an AWS Spend limit is active." >&2
fi

if [[ ! -f infra/.deploy-secret ]]; then
  openssl rand -hex 32 > infra/.deploy-secret
  chmod 600 infra/.deploy-secret
fi

npm ci --prefix frontend
npm ci --prefix infra

STATIC_EXPORT=true NEXT_PUBLIC_API_URL=/api NEXT_PUBLIC_ALLOW_REGISTRATION=false NEXT_PUBLIC_DIRECT_S3_UPLOAD=true \
  npm --prefix frontend run build

export LIFEHUB_CLOUDFRONT_ORIGIN_SECRET="$(cat infra/.deploy-secret)"
cd infra
npm run build

account_id="$(aws sts get-caller-identity --query Account --output text)"
npx cdk bootstrap "aws://${account_id}/${core_region}"
if [[ "$edge_region" != "$core_region" ]]; then
  npx cdk bootstrap "aws://${account_id}/${edge_region}"
fi

cdk_parameters=(
  --parameters "LifeHubCore:RailsMasterKey=${RAILS_MASTER_KEY}"
  --parameters "LifeHubCore:DeviseJwtSecret=${DEVISE_JWT_SECRET_KEY}"
  --parameters "LifeHubCore:DbWindowLimit=${db_window_limit}"
  --parameters "LifeHubCore:AuroraEngineVersion=${aurora_engine_version}"
)
npx cdk deploy LifeHubCore "${cdk_parameters[@]}"

migration_response="$(mktemp "${TMPDIR:-/tmp}/lifehub-migration.XXXXXX")"
trap 'rm -f "$migration_response"' EXIT
function_error="$(aws lambda invoke \
  --function-name lifehub-production-migrate \
  --cli-binary-format raw-in-base64-out \
  --cli-read-timeout 900 \
  --payload '{}' \
  "$migration_response" \
  --query FunctionError \
  --output text)"

if [[ "$function_error" != "None" ]]; then
  cat "$migration_response" >&2
  echo "Database migrations failed; the frontend deployment was stopped." >&2
  exit 1
fi

npx cdk deploy LifeHubEdge
echo "LifeHub deployment completed. Check the LifeHubUrl output from the LifeHubEdge stack."
