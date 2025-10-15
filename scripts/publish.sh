#!/bin/bash -eu

# the following are the publishing use cases:
## 1. branch - this could be a feature branch or main branch.  publish to: branch/${GITHUB_REF}/${GITHUB_SHA}
## 2. release candidate - this is a release candidate.  publish to: tags/${tag}
## 3. release - this is a release.  copy from RC and publish to: tags/${tag}


# Determine the branch and target env.
# shellcheck disable=SC1091    # VS code won't enable following the files.
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
# shellcheck disable=SC1091    # VS code won't enable following the files.
source "$(dirname "${BASH_SOURCE[0]}")/_util.sh"

: "${TARGET_BUCKET=duploservices-github-duplo-backend-227120241369}"
: "${DUPLO_TENANT_ID="11218c6a-7c74-4456-a122-21116f97ace5"}"

# Determine if this is a tag-based build (RC or Release)
if [ -n "${GITHUB_TAG:-}" ]; then
  # Use case #2 or #3: This is a tag (either RC or Release)
  export TARGET_PREFIX="tag/${GITHUB_TAG}"
  export TARGET_LATEST="tag/${GITHUB_TAG}"
  
  # Check if this is a release (not an RC)
  if [[ ! "$GITHUB_TAG" =~ -rc\. ]]; then
    # Use case #3: This is a RELEASE tag - we need to copy from RC
    : "${RC_VERSION:?ERROR: RC_VERSION must be set when promoting a release tag}"
    export IS_RELEASE_PROMOTION=true
    export RC_PREFIX="tag/v${RC_VERSION}"
  else
    # Use case #2: This is an RC tag - use built artifact
    export IS_RELEASE_PROMOTION=false
  fi
else
  # Use case #1: This is a branch build
  export TARGET_PREFIX="branch/${GITHUB_REF}/${GITHUB_SHA}"
  export IS_RELEASE_PROMOTION=false
  
  if [ "$GITHUB_REF" = "main" ]; then
    export TARGET_LATEST="latest"
  else
    export TARGET_LATEST="branch/${GITHUB_REF}/latest"
  fi
fi

export TARGET_BUCKET TARGET_PREFIX TARGET_LATEST

do_publish() {
  local name="$1"
  local filename="$2"
  
  if [ "${IS_RELEASE_PROMOTION:-false}" = "true" ]; then
    # Use case #3: Copy from RC location (no build artifact)
    echo "::group::Promoting $name package from RC to Release" &&
    echo "Copying from RC: s3://$TARGET_BUCKET/$RC_PREFIX/$name.zip" &&
    echo "Publishing to: s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip" &&
    with_aws aws s3 cp "s3://$TARGET_BUCKET/$RC_PREFIX/$name.zip" "s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip" &&
    echo "::endgroup::" &&
    echo "::group::$name package S3 links" &&
    cat <<-EOF &&
Release archive links (MSP account, github tenant):

- Promoted from:  s3://$TARGET_BUCKET/$RC_PREFIX/$name.zip
- AWS console:    https://console.aws.amazon.com/s3/buckets/${TARGET_BUCKET}?region=us-west-2&prefix=${TARGET_PREFIX}/
- AWS CLI:        s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip

EOF
    echo "::endgroup::"
  else
    # Use case #1 or #2: Use built artifact
    [ -r "$filename" ] || filename="dist/package-$name/$name.zip"

    echo "::group::Publishing $name package to S3" &&
    with_aws aws s3 cp "$filename" "s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip" &&
    with_aws aws s3 cp "s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip" "s3://$TARGET_BUCKET/$TARGET_LATEST/$name.zip" &&
    echo "::endgroup::" &&
    echo "::group::$name package S3 links" &&
    cat <<-EOF &&
UI archive links (MSP account, github tenant):

- AWS console:  https://console.aws.amazon.com/s3/buckets/${TARGET_BUCKET}?region=us-west-2&prefix=${TARGET_PREFIX}/
- AWS CLI:      s3://$TARGET_BUCKET/$TARGET_PREFIX/$name.zip

EOF
    echo "::endgroup::"
  fi
}

do_publish "$1" "$2" || exit 1
