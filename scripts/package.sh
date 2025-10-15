#!/bin/bash -eu

artifact="$1" ; shift
config="${1:-Debug}"

GITHUB_SHA="${GITHUB_SHA:-}
GITHUB_REF_NAME="${GITHUB_REF_NAME:-}

timestamp="$(TZ=UTC date +%Y%m%d-Z-%H%M%S)"

do_artifact() {
	local name="$1" source="$2"
	local extra="scripts/package-$name-extra.txt"
	local targetdir targetzip
	targetdir="dist/$name"
	targetzip="$targetdir.zip"

	# Remove any old output
	echo "$targetzip: purging any old output"
	rm -f "$targetzip"
	echo "$targetdir: purging any old output"
	rm -rf "$targetdir"
	mkdir -p "$targetdir"

	# Copy the build output
	echo "$targetdir: adding build output"
	echo "$targetdir:   . <- $source"
	cp -a "$source"/* "$targetdir"

	# Copy the extra files
	if [ -f "$extra" ]
	then
		echo "$targetdir: adding extra files"
		while read -r esrc edest
		do 
			esrc="$(echo "$esrc" | xargs)"   # trim spaces
			edest="$(echo "$edest" | xargs)" # trim spaces
			echo "$targetdir:   $edest <- $esrc"
			mkdir -p "$targetdir/$edest"

			# shellcheck disable=SC2086   # we want globbing on $esrc
			cp -a $esrc "$targetdir/$edest"
		done < "$extra"
	fi

	# Generate and copy the build metadata
  	echo '{ "timestamp" : "'"$timestamp"'", "sha" : "'"$GITHUB_SHA"'", "ref" : "'"$GITHUB_REF_NAME"'"}' >"$targetdir"/build-metadata.json

	# Create the target zip
	echo "$targetzip: creating archive"
	targetzip="$(pwd -P)/$targetzip"

	# shellcheck disable=SC2035   # 7z does not support "--" options, and no filenames will start with "-"
	(cd "$targetdir/net8.0" && 7z a -tzip -r "$targetzip" *)

	# Dump the target zip for debugging
	7z l "$targetzip"
}

echo "::group::Building Duplo.ai.studio archive"
do_artifact Duplo.ai.studio "Duplo.ai.studio/bin/$config"
echo "::endgroup::"
