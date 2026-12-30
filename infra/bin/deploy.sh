#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"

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

if ! core_stack_status="$(aws cloudformation list-stacks \
  --region "$core_region" \
  --query "StackSummaries[?StackName=='LifeHubCore' && StackStatus!='DELETE_COMPLETE'] | [0].StackStatus" \
  --output text 2>/dev/null)"; then
  echo "Could not inspect LifeHubCore in CloudFormation; check AWS CLI connectivity and cloudformation:ListStacks. No deployment was started." >&2
  exit 1
fi
if ! edge_stack_status="$(aws cloudformation list-stacks \
  --region "$edge_region" \
  --query "StackSummaries[?StackName=='LifeHubEdge' && StackStatus!='DELETE_COMPLETE'] | [0].StackStatus" \
  --output text 2>/dev/null)"; then
  echo "Could not inspect LifeHubEdge in CloudFormation; check AWS CLI connectivity and cloudformation:ListStacks. No deployment was started." >&2
  exit 1
fi

for stack in "LifeHubCore:$core_stack_status" "LifeHubEdge:$edge_stack_status"; do
  stack_name="${stack%%:*}"
  stack_status="${stack#*:}"
  case "$stack_status" in
    None|CREATE_COMPLETE|UPDATE_COMPLETE|UPDATE_ROLLBACK_COMPLETE|REVIEW_IN_PROGRESS)
      ;;
    *)
      echo "${stack_name} is in ${stack_status}. Resolve or delete that stack before deployment; no build or AWS resource changes were started." >&2
      exit 1
      ;;
  esac
done

if ! account_id="$(aws sts get-caller-identity --region "$core_region" --query Account --output text 2>/dev/null)"; then
  echo "Could not read the active AWS account; check AWS CLI connectivity and authentication. No deployment was started." >&2
  exit 1
fi

if [[ -n "${LIFEHUB_CUSTOM_DOMAIN_NAME:-}" || -n "${LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN:-}" ]]; then
  if [[ -z "${LIFEHUB_CUSTOM_DOMAIN_NAME:-}" || -z "${LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN:-}" ]]; then
    echo "Set both LIFEHUB_CUSTOM_DOMAIN_NAME and LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN, or leave both unset." >&2
    exit 1
  fi
  if [[ "${LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN}" != "arn:aws:acm:us-east-1:${account_id}:certificate/"* ]]; then
    echo "LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN must be an ACM certificate ARN from this account in us-east-1." >&2
    exit 1
  fi
  if ! certificate_details="$(aws acm describe-certificate \
    --region us-east-1 \
    --certificate-arn "$LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN" \
    --query 'Certificate.{Status:Status,Names:SubjectAlternativeNames}' \
    --output json 2>/dev/null)"; then
    echo "Could not inspect the CloudFront certificate in us-east-1. Confirm account access to that Region and acm:DescribeCertificate; no deployment was started." >&2
    exit 1
  fi
  certificate_check="$(LIFEHUB_DOMAIN_NAME="$LIFEHUB_CUSTOM_DOMAIN_NAME" node -e '
let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { input += chunk; });
process.stdin.on("end", () => {
  const certificate = JSON.parse(input);
  const domain = process.env.LIFEHUB_DOMAIN_NAME;
  const matches = (certificate.Names ?? []).some((name) =>
    name === domain || (
      name.startsWith("*.") &&
      domain.endsWith(name.slice(1)) &&
      domain.split(".").length === name.split(".").length
    )
  );
  process.stdout.write(`${certificate.Status}:${matches}`);
});
' <<< "$certificate_details")"
  if [[ "$certificate_check" != "ISSUED:true" ]]; then
    echo "The CloudFront certificate is not ISSUED for ${LIFEHUB_CUSTOM_DOMAIN_NAME} (${certificate_check}). Finish DNS validation or use a matching certificate; no deployment was started." >&2
    exit 1
  fi
fi

resource_conflicts=()

record_if_resource_exists() {
  local label="$1"
  shift
  local response
  if response="$("$@" 2>&1)"; then
    resource_conflicts+=("$label")
    return
  fi

  case "$response" in
    *ResourceNotFoundException*|*DBClusterNotFoundFault*|*"(404)"*|*"Not Found"*)
      ;;
    *"(301)"*|*PermanentRedirect*)
      resource_conflicts+=("$label")
      ;;
    *)
      echo "Could not verify whether ${label} exists. Check AWS CLI permissions and connectivity; no build or AWS resource changes were started." >&2
      exit 1
      ;;
  esac
}

if [[ "$core_stack_status" == "None" || "$core_stack_status" == "REVIEW_IN_PROGRESS" ]]; then
  record_if_resource_exists "S3 bucket lifehub-files-${account_id}-${core_region}" \
    aws s3api head-bucket --region "$core_region" --bucket "lifehub-files-${account_id}-${core_region}"
  record_if_resource_exists "DynamoDB table lifehub-monthly-db-windows" \
    aws dynamodb describe-table --region "$core_region" --table-name lifehub-monthly-db-windows
  record_if_resource_exists "Secrets Manager secret /lifehub/production/database" \
    aws secretsmanager describe-secret --region "$core_region" --secret-id /lifehub/production/database
  record_if_resource_exists "Aurora cluster lifehub-production" \
    aws rds describe-db-clusters --region "$core_region" --db-cluster-identifier lifehub-production

  for log_group in /aws/lambda/lifehub-production-api /aws/lambda/lifehub-production-migrate; do
    if ! log_group_count="$(aws logs describe-log-groups \
      --region "$core_region" \
      --log-group-name-prefix "$log_group" \
      --query "length(logGroups[?logGroupName=='${log_group}'])" \
      --output text 2>/dev/null)"; then
      echo "Could not inspect CloudWatch log group ${log_group}; check connectivity and logs:DescribeLogGroups. No deployment was started." >&2
      exit 1
    fi
    if [[ "$log_group_count" != "0" ]]; then
      resource_conflicts+=("CloudWatch log group ${log_group}")
    fi
  done
fi

if [[ "$edge_stack_status" == "None" || "$edge_stack_status" == "REVIEW_IN_PROGRESS" ]]; then
  record_if_resource_exists "S3 bucket lifehub-web-${account_id}-${edge_region}" \
    aws s3api head-bucket --region "$edge_region" --bucket "lifehub-web-${account_id}-${edge_region}"
fi

if (( ${#resource_conflicts[@]} > 0 )); then
  echo "Named resources from an earlier or separate deployment already exist without a completed LifeHub stack:" >&2
  printf '  - %s\n' "${resource_conflicts[@]}" >&2
  echo "Inspect them first. Remove only confirmed empty remnants from this failed first deployment, then rerun; no build or AWS resource changes were started." >&2
  exit 1
fi

if [[ "$core_stack_status" == "None" || "$core_stack_status" == "REVIEW_IN_PROGRESS" ]]; then
  : "${RAILS_MASTER_KEY:?Set RAILS_MASTER_KEY before the first deployment}"
  : "${DEVISE_JWT_SECRET_KEY:?Set DEVISE_JWT_SECRET_KEY before the first deployment}"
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

STATIC_EXPORT=true NEXT_PUBLIC_API_URL=/api NEXT_PUBLIC_ALLOW_REGISTRATION=true NEXT_PUBLIC_DIRECT_S3_UPLOAD=true \
  npm --prefix frontend run build

export LIFEHUB_CLOUDFRONT_ORIGIN_SECRET="$(cat infra/.deploy-secret)"
cd infra
npm run build

npx cdk bootstrap "aws://${account_id}/${core_region}"
if [[ "$edge_region" != "$core_region" ]]; then
  npx cdk bootstrap "aws://${account_id}/${edge_region}"
fi

cdk_parameters=(--parameters "LifeHubCore:DbWindowLimit=${db_window_limit}")
if [[ -n "${RAILS_MASTER_KEY:-}" ]]; then
  cdk_parameters+=(--parameters "LifeHubCore:RailsMasterKey=${RAILS_MASTER_KEY}")
fi
if [[ -n "${DEVISE_JWT_SECRET_KEY:-}" ]]; then
  cdk_parameters+=(--parameters "LifeHubCore:DeviseJwtSecret=${DEVISE_JWT_SECRET_KEY}")
fi
npx cdk deploy LifeHubCore --previous-parameters true "${cdk_parameters[@]}"

echo "Waiting until Aurora is available inside the private VPC before running database migrations."
aurora_network_state="pending"
for ((attempt = 1; attempt <= 90; attempt++)); do
  aurora_network_state="$(aws rds describe-db-clusters \
    --region "$core_region" \
    --db-cluster-identifier lifehub-production \
    --output json | node -e '
let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { input += chunk; });
process.stdin.on("end", () => {
  const cluster = JSON.parse(input).DBClusters?.[0];
  if (!cluster) {
    process.stdout.write("missing");
    return;
  }
  process.stdout.write([
    cluster.Status ?? "unknown",
    String(cluster.VPCNetworkingEnabled).toLowerCase(),
    String(cluster.InternetAccessGatewayEnabled).toLowerCase(),
  ].join(":"));
});
')"
  if [[ "$aurora_network_state" == "available:true:false" ]]; then
    break
  fi
  if (( attempt % 6 == 0 )); then
    echo "Aurora private networking is still starting (${aurora_network_state}); checking again."
  fi
  sleep 10
done
if [[ "$aurora_network_state" != "available:true:false" ]]; then
  echo "Aurora did not become private and available within 15 minutes (last state: ${aurora_network_state}). The migration Lambda was not invoked." >&2
  exit 1
fi
echo "Aurora is available with VPC networking enabled and internet access gateway disabled."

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
