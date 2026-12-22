#!/usr/bin/env bash
# simulate.sh plan | fetch | play | save: one request, a commit in the project that holds everything it needs.
. "$(dirname "$0")/lib.sh"
hex "$ID" 16; hex "$SHA" 40; tag="sim/$ID"
case "$1" in
  plan)
    fetch_commit p "$SHA"; cd p
    { private bash sb/scripts/fetch-dojo.sh && cp -r sb/dojo kit && private python3 apply.py sb/dojo && tar czf "$T/kit.tgz" sb/dojo kit; } > "$T/hidden.log" 2>&1 || fail "Could not prepare the simulation"
    n="$(jq '.shards | length' run/request.json)"; [ "$n" -ge 1 ] && [ "$n" -le 100 ] || fail "Bad request"
    save "$tag/kit" "$T/kit.tgz" || fail "Could not save the kit"
    echo "parts=$(jq -c '[.shards | keys[]]' run/request.json)" >> "$GITHUB_OUTPUT"; echo "$n parts" ;;
  fetch)
    fetch_commit p "$SHA"
    load "$tag/kit" "$T/kit" && tar xzf "$T/kit/kit.tgz" -C p || fail "Could not get the kit" ;;
  play)
    cd p; read -r start maps < <(jq -r --argjson i "$PART" '.shards[$i] | "\(.start) \(.maps)"' run/request.json)
    private python3 play.py "$start" "$maps" > "$T/play.log" 2>&1 && mv out.json "$T/part-$start.json" || touch "$T/broken" ;;
  save)
    if [ -f "$T/broken" ]; then
      cp "$T/play.log" "$T/error-$PART.txt"; save "$tag/error-$PART" "$T/error-$PART.txt" || true; fail "This part failed"
    fi
    save "$tag/part-$PART" "$T"/part-*.json || fail "Could not save the result"; echo "Part finished" ;;
esac
