#!/usr/bin/env bash
# check.sh fetch | test | publish: tests one commit. The keys are only given to the first and last step.
. "$(dirname "$0")/lib.sh"
hex "$SHA" 40
BASE=53b96d9072e29adb25caddcb68caf0a493dfeaa1
log="$T/$SHA.txt"
case "$1" in
  fetch)
    if [ "$EXP" = true ]; then fetch_commit p "$SHA" 53b96d9072e29adb25caddcb68caf0a493dfeaa1; else fetch_commit p "$SHA"; fi ;;
  test)
    cd p; ok=passed
    { private scripts/fetch-dojo.sh && private node --test test/*.test.mjs; } > "$log" 2>&1 || ok=failed
    if [ "$EXP" = true ] && [ $ok = passed ]; then
      { private node scripts/build.mjs && git show "$BASE:armies/candidate.json" > "$T/v0.json" \
        && private node scripts/baseline.mjs --seeds 100-129 --pool house starter v0="$T/v0.json" current=armies/candidate.json; } >> "$log" 2>&1 || ok=failed
    fi
    echo "$ok" > "$T/ok" ;;
  publish)
    ok="$(cat "$T/ok" 2> /dev/null || echo failed)"; [ -f "$log" ] || echo "The run stopped before the tests." > "$log"
    tag="checks-$(date -u +%Y-%m)"
    results release view "$tag" || results release create "$tag" --title "$tag" --notes "Test logs, one file per commit" || true
    retry results release upload "$tag" "$log" --clobber || fail "Could not save the result"
    state=success; [ "$ok" = passed ] || state=failure
    project api "repos/$PROJECT_REPO/statuses/$SHA" -f state=$state -f context="Tests" -f description="Tests $ok" \
      -f target_url="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID" > /dev/null || echo "::warning::The key may not mark commits"
    echo "Tests $ok"; [ "$ok" = passed ] ;;
esac
