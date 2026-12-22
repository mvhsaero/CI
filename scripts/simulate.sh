#!/usr/bin/env bash
# simulate.sh plan | kit | lock | fetch | play | save: one request, a commit in the project that holds everything it needs.
. "$(dirname "$0")/lib.sh"
hex "$ID" 16; hex "$SHA" 40
case "$1" in
  plan)
    fetch_commit p "$SHA"
    n="$(jq '.shards | length' p/run/request.json)"; [ "$n" -ge 1 ] && [ "$n" -le 100 ] || fail "Bad request"
    echo "parts=$(jq -c '[.shards | keys[]]' p/run/request.json)" >> "$GITHUB_OUTPUT"; echo "$n parts" ;;
  kit) # once per run, so every part has the same kit
    { cd p && retry private bash sb/scripts/fetch-dojo.sh && tar czf "$T/kit.tgz" sb/dojo; } > "$T/hidden.log" 2>&1 || fail "Could not prepare the kit" ;;
  lock)
    mkdir -p "$T/out"; openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -pass env:PROJECT_KEY -in "$T/kit.tgz" -out "$T/out/kit.bin" 2> /dev/null || fail "Could not lock the kit" ;;
  fetch)
    fetch_commit p "$SHA"
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass env:PROJECT_KEY -in "$T/kit/kit.bin" 2> /dev/null | tar xzf - -C p 2> /dev/null || fail "Could not open the kit" ;;
  play)
    cd p; read -r start maps < <(jq -r --argjson i "$PART" '.shards[$i] | "\(.start) \(.maps)"' run/request.json)
    # A failure is only reported after its log is locked.
    { cp -r sb/dojo kit && private python3 apply.py sb/dojo \
      && private python3 play.py "$start" "$maps" && mv out.json "$T/part-$start.json"; } > "$T/play.log" 2>&1 || touch "$T/broken" ;;
  save)
    if [ -f "$T/broken" ]; then cp "$T/play.log" "$T/error-$PART.txt"; seal "error-$PART" "$T/error-$PART.txt"; echo "::error::This part failed"
    else seal "part-$PART" "$T"/part-*.json; echo "Part finished"; fi ;;
esac
