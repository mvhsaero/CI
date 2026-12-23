# Shared steps. Nothing from the project may reach the public log, so errors only say which step failed.
set -euo pipefail
T="${RUNNER_TEMP:-$(mktemp -d)}"
PROJECT_URL="${PROJECT_URL:-https://github.com/${PROJECT_REPO:-}.git}"; RESULTS_URL="${RESULTS_URL:-https://github.com/${RESULTS_REPO:-}.git}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { echo "::error::$1"; exit 1; }
hex() { [[ "$1" =~ ^[0-9a-f]{$2}$ ]] || fail "Bad input"; }
# Project code may not write to the public run page either.
private() { env -u GITHUB_STEP_SUMMARY -u GITHUB_OUTPUT -u GITHUB_ENV -u GITHUB_PATH "$@"; }
retry() { local n; for n in 1 2 3 4; do "$@" && return 0; sleep $((n * 5)); done; return 1; }

# with_key KEY git ...: git with this one token and no other login. The token is never part of a command line.
with_key() {
  local auth; auth="$(printf 'x-access-token:%s' "$1" | base64 | tr -d '\n')"; shift
  GIT_TERMINAL_PROMPT=0 GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=credential.helper GIT_CONFIG_VALUE_0= \
    GIT_CONFIG_KEY_1=http.https://github.com/.extraheader GIT_CONFIG_VALUE_1="AUTHORIZATION: basic $auth" "$@" 2>> "$T/hidden.log"
}
project() { with_key "${PROJECT_KEY:-}" "$@"; }
results() { with_key "${RESULTS_KEY:-}" "$@"; }

# fetch_commit FOLDER SHA [MORE SHAS]: only these commits, without their history
fetch_commit() {
  local dir="$1"; shift
  mkdir -p "$dir"; git -C "$dir" init -q 2> /dev/null
  retry project git -C "$dir" fetch -q --depth 1 "$PROJECT_URL" "$@" || fail "Could not read the project"
  git -C "$dir" checkout -q "$1" 2>> "$T/hidden.log" || fail "Could not read the project"
}

# seal NAME FILES...: locks files so that only the owners of the two private keys can open them, each with their own key. Nothing else ever leaves a run.
seal() {
  local n="$1" d; shift; d="$(mktemp -d "$T/s.XXXXXX")"; cp "$@" "$d"; mkdir -p "$T/out"
  tar czf - -C "$d" . | openssl cms -encrypt -binary -aes-256-cbc -outform DER -out "$T/out/$n.bin" "$HERE/results.pem" "$HERE/results-2.pem" 2>> "$T/hidden.log" || fail "Could not lock the result"
}
