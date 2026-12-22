#!/usr/bin/env bash
# Lists commits that have no result yet: branches that belong to a pull request, and main.
. "$(dirname "$0")/lib.sh"
refs="$(project git ls-remote "$PROJECT_URL" 'refs/heads/*' 'refs/pull/*/head')" || fail "Could not read the project"
tested="$(results git ls-remote "$RESULTS_URL" 'refs/heads/check/*')" || fail "Could not read the results"
recent="$(gh api "repos/$GITHUB_REPOSITORY/actions/artifacts?per_page=100" --jq '.artifacts[].name | select(startswith("check-")) | "x\trefs/heads/check/" + ltrimstr("check-")')" || fail "Could not read earlier runs"
tested="$tested"$'\n'"$recent"
todo="$(jq -nc --arg refs "$refs" --arg tested "$tested" '
  def rows: split("\n") | map(select(length > 0) | split("\t") | {sha: .[0], ref: .[1]});
  ($tested | rows | map(.ref | ltrimstr("refs/heads/check/"))) as $done
  | ($refs | rows) as $all | ($all | map(select(.ref | startswith("refs/pull/")) | .sha)) as $pulls
  | $all | map(select(.ref | startswith("refs/heads/")))
  | map(select(.ref == "refs/heads/main" or (.sha | IN($pulls[]))) | select(.sha | IN($done[]) | not))
  | group_by(.sha) | map({sha: .[0].sha, exp: any(.[]; .ref | startswith("refs/heads/exp/"))}) | .[:20]')"
echo "commits=$todo" >> "$GITHUB_OUTPUT"
echo "$(jq length <<< "$todo") commits to test"
