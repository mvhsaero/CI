#!/usr/bin/env bash
# Lists commits that have no result yet: heads of open pull requests, and main.
. "$(dirname "$0")/lib.sh"
heads="$( { project api "repos/$PROJECT_REPO/pulls?state=open&per_page=100" --jq '.[] | [.head.sha, (.head.ref | startswith("exp/"))] | @tsv' \
  && project api "repos/$PROJECT_REPO/commits/main" --jq '[.sha, false] | @tsv'; } )" || fail "Could not read the project"
tested=""
for month in $(jq -nr '(now | strftime("%Y-%m-01T00:00:00Z") | fromdate) as $first | now, $first - 86400 | strftime("%Y-%m")'); do
  tested+="$(GH_TOKEN="$RESULTS_KEY" gh release view "checks-$month" -R "$RESULTS_REPO" --json assets --jq '.assets[].name' 2>> "$T/hidden.log" || true)"$'\n'
done
todo="$(while IFS=$'\t' read -r sha exp; do
  hex "$sha" 40; grep -qx "$sha.txt" <<< "$tested" || printf '{"sha":"%s","exp":%s}\n' "$sha" "$exp"
done <<< "$heads" | jq -sc 'unique_by(.sha) | .[:20]')"
echo "commits=$todo" >> "$GITHUB_OUTPUT"
echo "$(jq length <<< "$todo") commits to test"
