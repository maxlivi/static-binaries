#!/bin/sh
# Tag HEAD as the next free YYYY.MM[.N] and start the build that publishes it.
# Used by the monthly workflow; needs GH_TOKEN with contents and actions write.
set -eu
git fetch -q --tags origin
month=$(date -u +%Y.%m)
tag=$month
n=0
while git rev-parse -q --verify "refs/tags/$tag" >/dev/null; do
	n=$((n + 1))
	tag=$month.$n
done
git -c user.name="github-actions[bot]" \
	-c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
	tag -a "$tag" -m "static-binaries $tag ($1)"
git push -q origin "refs/tags/$tag"
# a tag pushed with GITHUB_TOKEN starts no workflow: start the build by hand
gh workflow run build.yml --ref "$tag"
echo "released $tag"
