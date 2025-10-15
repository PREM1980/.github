#!/bin/bash -eu

# Utility functions for errors, etc.
out() { echo "$0:" "$@" ; }
err() { echo "$0:" "$@" 1>&2 ; }
die() { err "$@" ; exit 1 ; }
logged() { err "$@"; "$@" ; }

# Utility function to make a duplo API call with curl, and output JSON.
duplo_api() {
  local path="${1:-}"
  [ $# -eq 0 ] || shift

  [ -z "${path:-}" ] && die "internal error: no API path was given"
  [ -z "${duplo_host:-}" ] && die "internal error: duplo_host environment variable must be set"
  [ -z "${duplo_token:-}" ] && die "internal error: duplo_token environment variable must be set"

  curl -Ssf -H 'Content-type: application/json' -H "Authorization: Bearer $duplo_token" "$@" "${duplo_host}/${path}"
}

# Utility function to output a duplo tenant ID by name.
get_duplo_tenant_id() {
  local tenant="$1"
  duplo_api admin/GetTenantsForUser | jq -r '.[] | select(.AccountName == "'"$tenant"'") | .TenantId'
}

# Utility function to set up AWS credentials before running a command.
with_aws() {
  local duplo_tenant_id="${DUPLO_TENANT_ID:-}"
  [ -z "$duplo_tenant_id" ] && duplo_tenant_id="${duplo_default_tenant_id:-}"

  # Run the command in the configured way.
  case "${AWS_RUNNER:-duplo}" in
  env)
    [ -z "${profile:-}" ] && die "internal error: no AWS profile selected"
    env AWS_PROFILE="$profile" AWS_SDK_LOAD_CONFIG=1 "$@"
    ;;
  duplo)
    # Get just-in-time AWS credentials from Duplo and use them to execute the command.
    unset AWS_PROFILE
    # shellcheck disable=SC2046     # NOTE: we want word splitting
    env AWS_SDK_LOAD_CONFIG=1 \
        $( duplo_api "subscriptions/${duplo_tenant_id}/GetAwsConsoleTokenUrl" |
            jq -r '{AWS_ACCESS_KEY_ID: .AccessKeyId, AWS_SECRET_ACCESS_KEY: .SecretAccessKey, AWS_REGION: .Region, AWS_DEFAULT_REGION: .Region, AWS_SESSION_TOKEN: .SessionToken} | to_entries | map("\(.key)=\(.value)") | .[]' |
            tr -d '\r'
        ) "$@"
    ;;
  esac
}
