#!/bin/bash
# post.sh NAME DIR : sends the files in DIR now, without waiting for the round to end
H=$(git rev-parse HEAD); cd "$2" && [ -n "$(ls)" ] || exit 0
COPYFILE_DISABLE=1 tar cf /tmp/p.tar .; printf '{"encoding":"base64","content":"' > /tmp/p.json; base64 -i /tmp/p.tar | tr -d '\n' >> /tmp/p.json; printf '"}' >> /tmp/p.json
b=$(gh api repos/$GITHUB_REPOSITORY/git/blobs --input /tmp/p.json --jq .sha)
gh api repos/$GITHUB_REPOSITORY/check-runs -f name="round-$1" -f head_sha="$H" -f status=completed -f conclusion=neutral -f 'output[title]=part' -f 'output[summary]=part' -f "output[text]=$(printf 'part of %s: %s files\nBLOB %s' "$1" "$(ls | wc -l)" "$b")" --jq .id
