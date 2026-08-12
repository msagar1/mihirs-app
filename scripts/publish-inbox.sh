#!/bin/bash
# Watch an iCloud Drive inbox for .html files, move them into public/tools/,
# and publish. Invoked by the launchd agent app.mihirs.publish.
#
# Runs unattended, so it assumes nothing about the interactive shell:
# PATH is set explicitly (node comes from mise, git from Homebrew) and git
# never prompts (BatchMode). Safe to run at any time — it exits immediately
# when the inbox is empty.

set -uo pipefail

REPO="$HOME/code/mihirs.app"
INBOX="$HOME/Library/Mobile Documents/com~apple~CloudDocs/PublishInbox"
DEST="$REPO/public/tools"
LOG="$HOME/Library/Logs/mihirs-app-publish.log"
LOCK="/tmp/mihirs-app-publish.lock"

# launchd gives us almost no PATH. mise-managed node, Homebrew git.
export PATH="$HOME/.local/share/mise/installs/node/22/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
# Never hang waiting on a passphrase/host prompt — fail fast and retry later.
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=15"

log() { printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG"; }

# Single instance: mkdir is atomic. A stale lock from a crash is cleared after 1h.
if ! mkdir "$LOCK" 2>/dev/null; then
  if [ -d "$LOCK" ] && [ -z "$(find "$LOCK" -maxdepth 0 -mmin -60)" ]; then
    log "clearing stale lock"
    rmdir "$LOCK" 2>/dev/null && mkdir "$LOCK" 2>/dev/null || exit 0
  else
    exit 0
  fi
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

mkdir -p "$INBOX" "$DEST" "$(dirname "$LOG")"
cd "$REPO" || { log "ERROR: repo not found at $REPO"; exit 1; }

shopt -s nullglob

# iCloud keeps not-yet-downloaded files as hidden .name.icloud placeholders.
# Ask for the real file; it'll be there on a later run.
for ph in "$INBOX"/.*.icloud; do
  log "requesting iCloud download: $(basename "$ph")"
  /usr/bin/brctl download "$ph" 2>/dev/null
done

# Wait for a file to stop changing before touching it — launchd fires the moment
# a file appears, which can be mid-download. Returns 1 if it never settles.
settle() {
  local f="$1" last="" cur="" i
  for i in $(seq 1 15); do
    cur=$(stat -f '%z-%m' "$f" 2>/dev/null) || return 1
    [ -n "$last" ] && [ "$cur" = "$last" ] && return 0
    last="$cur"
    sleep 2
  done
  return 1
}

moved=0
for f in "$INBOX"/*.html "$INBOX"/*.htm "$INBOX"/*.HTML; do
  [ -f "$f" ] || continue

  if ! settle "$f"; then
    log "skipping $(basename "$f") — still syncing, will retry"
    continue
  fi

  base="$(basename "$f")"
  slug=$(printf '%s' "${base%.*}" \
    | tr '[:upper:]' '[:lower:]' \
    | sed -e 's/[^a-z0-9]\{1,\}/-/g' -e 's/^-//' -e 's/-$//')
  [ -z "$slug" ] && slug="page"
  # A leading _ would hide the page from the homepage listing.
  slug="${slug#_}"

  # Same name = update that page. Git keeps the history.
  if mv -f "$f" "$DEST/$slug.html"; then
    log "staged $slug.html (from $base)"
    moved=$((moved + 1))
  else
    log "ERROR: could not move $base"
  fi
done

if [ "$moved" -gt 0 ]; then
  if npm run build >>"$LOG" 2>&1; then
    git add -A
    git commit -q -m "publish: $moved page(s) from inbox" >>"$LOG" 2>&1
    log "committed $moved page(s)"
  else
    log "ERROR: build failed — pages staged but not committed"
    exit 1
  fi
fi

# Push anything unpushed. This also retries commits from a run where the push
# failed because 1Password was locked.
if [ -n "$(git log origin/main..HEAD --oneline 2>/dev/null)" ]; then
  if git push -q origin main >>"$LOG" 2>&1; then
    log "pushed — live in ~1 min"
  else
    log "PUSH FAILED (1Password locked or offline?) — will retry next run"
    exit 1
  fi
fi

exit 0
