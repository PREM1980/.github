#!/bin/bash -eu

# Default branch and target environment.
# shellcheck disable=SC2223   # there is no globbing below
: ${GITHUB_SHA="$(git rev-parse HEAD)"}
: ${GITHUB_SHORT_SHA="$(git rev-parse --short HEAD)"}
: ${GITHUB_REF="$(git rev-parse --abbrev-ref HEAD)"}
: ${GITHUB_TAG="$(git describe --exact-match --tags "$(git log -n1 --pretty='%h')" 2>/dev/null)"}
: ${duplo_host="https://prod.duplocloud.net"}

# Clean up the branch name.
GITHUB_REF=${GITHUB_REF#refs/heads/}

# Make these changes available to the caller.
export GITHUB_SHA GITHUB_SHORT_SHA GITHUB_REF GITHUB_TAG
