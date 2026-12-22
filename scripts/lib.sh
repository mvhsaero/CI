# Shared steps. Nothing from the project may reach the public log, so errors only say which step failed.
set -euo pipefail
T="${RUNNER_TEMP:-$(mktemp -d)}"
fail() { echo "::error::$1"; exit 1; }
hex() { [[ "$1" =~ ^[0-9a-f]{$2}$ ]] || fail "Bad input"; }
project() { GH_TOKEN="$PROJECT_KEY" gh "$@" 2>> "$T/hidden.log"; }
results() { GH_TOKEN="$RESULTS_KEY" gh "$@" -R "$RESULTS_REPO" > /dev/null 2>> "$T/hidden.log"; }
# Project code may not write to the public run page either.
private() { env -u GITHUB_STEP_SUMMARY -u GITHUB_OUTPUT -u GITHUB_ENV -u GITHUB_PATH "$@"; }
retry() { local n; for n in 1 2 3 4; do "$@" && return 0; sleep $((n * 5)); done; return 1; }

# fetch_commit FOLDER SHA [MORE SHAS]: only these commits, without their history
fetch_commit() {
  local dir="$1" auth; shift
  auth="$(printf 'x-access-token:%s' "$PROJECT_KEY" | base64 | tr -d '\n')"
  echo "::add-mask::$auth"
  mkdir -p "$dir"; git -C "$dir" init -q 2> /dev/null
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $auth" \
    retry git -C "$dir" fetch -q --depth 1 "https://github.com/$PROJECT_REPO.git" "$@" 2>> "$T/hidden.log" || fail "Could not read the project"
  git -C "$dir" checkout -q "$1" 2>> "$T/hidden.log" || fail "Could not read the project"
}
