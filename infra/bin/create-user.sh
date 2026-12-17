#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${LIFEHUB_USER_EMAIL:-}" ]]; then
  read -r -p "Email: " LIFEHUB_USER_EMAIL
fi
if [[ -z "${LIFEHUB_USER_NAME:-}" ]]; then
  read -r -p "Name: " LIFEHUB_USER_NAME
fi

if [[ -z "${LIFEHUB_USER_PASSWORD:-}" ]]; then
  read -r -s -p "Password (at least 12 characters): " LIFEHUB_USER_PASSWORD
  printf '\n'
fi

if [[ ${#LIFEHUB_USER_PASSWORD} -lt 12 ]]; then
  echo "Password must be at least 12 characters." >&2
  exit 1
fi

read -r -s -p "Confirm password: " password_confirmation
printf '\n'
if [[ "$LIFEHUB_USER_PASSWORD" != "$password_confirmation" ]]; then
  echo "Passwords do not match." >&2
  exit 1
fi
unset password_confirmation
export LIFEHUB_USER_EMAIL LIFEHUB_USER_NAME LIFEHUB_USER_PASSWORD

umask 077
payload_file="$(mktemp "${TMPDIR:-/tmp}/lifehub-create-user.XXXXXX")"
response_file="$(mktemp "${TMPDIR:-/tmp}/lifehub-create-user-response.XXXXXX")"
trap 'rm -f "$payload_file" "$response_file"; unset LIFEHUB_USER_PASSWORD' EXIT

node - "$payload_file" <<'NODE'
const fs = require("node:fs");

const payload = {
  operation: "create_user",
  email: process.env.LIFEHUB_USER_EMAIL,
  name: process.env.LIFEHUB_USER_NAME,
  password: process.env.LIFEHUB_USER_PASSWORD,
};
fs.writeFileSync(process.argv[2], JSON.stringify(payload), { mode: 0o600 });
NODE
unset LIFEHUB_USER_PASSWORD

function_error="$(aws lambda invoke \
  --function-name lifehub-production-migrate \
  --cli-binary-format raw-in-base64-out \
  --cli-read-timeout 900 \
  --payload "fileb://${payload_file}" \
  "$response_file" \
  --query FunctionError \
  --output text)"

if [[ "$function_error" != "None" ]]; then
  cat "$response_file" >&2
  exit 1
fi

cat "$response_file"
