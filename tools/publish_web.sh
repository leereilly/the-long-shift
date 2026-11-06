#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:?Usage: tools/publish_web.sh owner/repository}"
if [[ ! "$TARGET" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  printf 'Invalid GitHub repository: %s\n' "$TARGET" >&2
  exit 1
fi
if [[ ! -f "$ROOT/build/web/index.html" || ! -f "$ROOT/build/web/index.wasm" ]]; then
  printf 'Export the Web build before publishing.\n' >&2
  exit 1
fi
TEMP="$(mktemp -d "${TMPDIR:-/tmp}/shift-pages.XXXXXXXX")"
trap 'rm -rf "$TEMP"' EXIT
SOURCE="$(git -C "$ROOT" rev-parse HEAD)"
REMOTE="https://github.com/$TARGET.git"
if [[ -n "${PAGES_DEPLOY_KEY:-}" ]]; then
  KEY_FILE="$TEMP/deploy-key"
  printf '%s\n' "$PAGES_DEPLOY_KEY" > "$KEY_FILE"
  chmod 600 "$KEY_FILE"
  gh api meta --jq '.ssh_keys[] | "github.com " + .' > "$TEMP/known_hosts"
  export GIT_SSH_COMMAND="ssh -i $KEY_FILE -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$TEMP/known_hosts"
  REMOTE="git@github.com:$TARGET.git"
elif [[ -n "${GH_TOKEN:-}" ]]; then
  export GIT_CONFIG_COUNT=1
  export GIT_CONFIG_KEY_0="http.https://github.com/.extraheader"
  export GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
fi
git init --quiet --initial-branch=gh-pages "$TEMP/site"
cd "$TEMP/site"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git config credential.helper '!gh auth git-credential'
git remote add origin "$REMOTE"
if git ls-remote --exit-code --heads origin refs/heads/gh-pages > /dev/null; then
  git fetch --quiet --depth=1 origin gh-pages
  git checkout --quiet -B gh-pages FETCH_HEAD
  git rm --quiet -r --ignore-unmatch .
else
  RESULT=$?
  if [[ "$RESULT" -ne 2 ]]; then
    printf 'Could not inspect the remote gh-pages branch.\n' >&2
    exit "$RESULT"
  fi
fi
cp -R "$ROOT/build/web/." .
git add .
if git diff --cached --quiet; then
  printf 'The published build is already current.\n'
  exit 0
fi
MESSAGE="Deploy SHIFT HAPPENS web build

Source: $SOURCE

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
if [[ -n "${COPILOT_SESSION:-}" ]]; then
  MESSAGE="$MESSAGE
Copilot-Session: $COPILOT_SESSION"
fi
git commit --quiet -m "$MESSAGE"
git push origin gh-pages
