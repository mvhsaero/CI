#!/usr/bin/env bash
# second-project.sh find | prepare | fetch | test | lock | report: tests commits of the second project. Only find, fetch and report get its key.
. "$(dirname "$0")/lib.sh"
export GIT_LFS_SKIP_SMUDGE=1 GH_NO_HINTS=1
CONTEXT=checks
project_api() { GH_TOKEN="$PROJECT_KEY" gh api "$@" 2>> "$T/hidden.log"; }
# tell SHA pending|success|failure|error TEXT: shows the result next to the commit in the private repository
tell() {
  retry project_api "repos/$PROJECT_REPO/statuses/$1" -f state="$2" -f description="$3" -f context="$CONTEXT" \
    -f target_url="https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID" > /dev/null || fail "Could not report a result"
}
case "$1" in
  find) # main and branches with a pull request that have no result yet. Lost runs (pending for an hour) and stopped ones are tried again, stopped ones twice.
    [ -n "$PROJECT_REPO" ] && [ -n "$PROJECT_KEY" ] || fail "The second project's secrets are missing"
    refs="$(project git ls-remote "$PROJECT_URL" 'refs/heads/*' 'refs/pull/*/head')" || fail "Could not read the project"
    todo=()
    for sha in $(awk '$2 == "refs/heads/main" {print $1} $2 ~ "^refs/pull/" {pull[$1] = 1} $2 ~ "^refs/heads/" {head[$1] = 1} END {for (s in head) if (s in pull) print s}' <<< "$refs" | awk '!seen[$1]++'); do
      hex "$sha" 40
      new="$(project_api "repos/$PROJECT_REPO/commits/$sha/statuses?per_page=100" --jq "[.[] | select(.context == \"$CONTEXT\")]
        | length == 0 or (.[0].state == \"pending\" and (.[0].created_at | fromdate) < now - 3600) or (.[0].state == \"error\" and (map(select(.state == \"error\")) | length) < 3)")" || fail "Could not read earlier results"
      [ "$new" = true ] && todo+=("$sha")
      [ ${#todo[@]} -ge 10 ] && break
    done
    for sha in ${todo[@]+"${todo[@]}"}; do tell "$sha" pending "Running"; done
    echo "commits=$(printf '%s\n' ${todo[@]+"${todo[@]}"} | jq -Rnc '[inputs | select(length > 0)]')" >> "$GITHUB_OUTPUT"
    echo "${#todo[@]} commits to test" ;;
  fetch) hex "$SHA" 40; fetch_commit p "$SHA" ;;
  prepare) command -v uv > /dev/null || retry pipx install uv==0.14.0 >> "$T/hidden.log" 2>&1 || fail "Could not prepare the machine" ;;
  test)
    cd p
    if private bash tools/ci/run.sh > "$T/all.txt" 2>&1; then echo "Tests passed"; else fail "Tests failed"; fi ;;
  lock) # this project's output is locked with its own certificate
    hex "$SHA" 40; [ -f "$T/all.txt" ] || echo "The run stopped before the tests." > "$T/all.txt"
    rm -rf "$T/locked"; mkdir "$T/locked" # only the file made here is uploaded
    openssl cms -encrypt -binary -aes-256-cbc -outform DER -in "$T/all.txt" -out "$T/locked/second-$SHA.bin" "$HERE/results-second.pem" 2>> "$T/hidden.log" || fail "Could not lock the result" ;;
  report) # the test jobs are named after their place in the list. Only a failed Test step counts as failed, and the newest attempt counts.
    jobs="$(retry gh api --paginate "repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/jobs?filter=all&per_page=100" --jq '.jobs | sort_by(.run_attempt)[] | "\(.name)\t\(if .conclusion == "failure" and all(.steps[]; .name != "Test" or .conclusion != "failure") then "stopped" else .conclusion end)"' 2>> "$T/hidden.log")" || fail "Could not read this run"
    n=0
    for sha in $(jq -r '.[]' <<< "$COMMITS"); do
      hex "$sha" 40
      case "$(awk -F'\t' -v j="second $n" '$1 == j {r = $2} END {print r}' <<< "$jobs")" in
        success) tell "$sha" success "All checks passed" ;;
        failure) tell "$sha" failure "Failed" ;;
        *) tell "$sha" error "The run stopped before it finished" ;;
      esac
      n=$((n + 1))
    done
    echo "$n results reported" ;;
  *) fail "Unknown step" ;;
esac
