# Shared steps. Nothing from the project may reach the public log, so errors only say which step failed.
set -euo pipefail
T="${RUNNER_TEMP:-$(mktemp -d)}"
HOST='github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl'
PROJECT_URL="${PROJECT_URL:-git@github.com:${PROJECT_REPO:-}.git}"; RESULTS_URL="${RESULTS_URL:-git@github.com:${RESULTS_REPO:-}.git}"
fail() { echo "::error::$1"; exit 1; }
hex() { [[ "$1" =~ ^[0-9a-f]{$2}$ ]] || fail "Bad input"; }
# Project code may not write to the public run page either.
private() { env -u GITHUB_STEP_SUMMARY -u GITHUB_OUTPUT -u GITHUB_ENV -u GITHUB_PATH "$@"; }
retry() { local n; for n in 1 2 3 4; do "$@" && return 0; sleep $((n * 5)); done; return 1; }

# with_key KEY git ...: git with this one key and GitHub's published host key. The key file only exists during the call.
with_key() {
  local f ok=0; f="$(mktemp -d "$T/k.XXXXXX")"; (umask 077; printf '%s\n' "$1" > "$f/key"); echo "$HOST" > "$f/hosts"; shift
  GIT_SSH_COMMAND="ssh -i $f/key -o IdentitiesOnly=yes -o UserKnownHostsFile=$f/hosts -o StrictHostKeyChecking=yes" "$@" 2>> "$T/hidden.log" || ok=$?
  rm -rf "$f"; return $ok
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

# save BRANCH FILES...: every result is one commit on its own branch, so runs never wait for each other
save() {
  local b="$1" d; shift; d="$(mktemp -d "$T/s.XXXXXX")"; cp "$@" "$d"
  git -C "$d" init -q 2> /dev/null; git -C "$d" add -A
  git -C "$d" -c user.name=CI -c user.email=ci@users.noreply.github.com commit -qm "$b" > /dev/null
  retry results git -C "$d" push -qf "$RESULTS_URL" "HEAD:refs/heads/$b"
}
load() { # BRANCH FOLDER
  mkdir -p "$2"; git -C "$2" init -q 2> /dev/null
  retry results git -C "$2" fetch -q --depth 1 "$RESULTS_URL" "refs/heads/$1" && git -C "$2" checkout -q FETCH_HEAD 2>> "$T/hidden.log"
}
