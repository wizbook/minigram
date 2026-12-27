#!/bin/bash
# Follow Telegram-iOS: when upstream master bumps versions.json "app", rebase the undergram branch,
# build the App Store IPA, upload it, and (AUTO_SUBMIT=1) submit the new version for review.
# Run by launchd com.wizbook.undergram.sync. Failure -> inbox drop for the operator, then exit 1.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); cd "$ROOT"
STATE=~/.config/undergram/last-shipped; LOG=~/.cache/undergram/sync.log
INBOX=~/dev/capital/inbox
fail() { mkdir -p "$INBOX"; printf '# undergram sync failed\n\n%s\n\nlog: %s\n' "$1" "$LOG" > "$INBOX/undergram-sync-$(date +%Y%m%d).md"; echo "FAIL $1"; exit 1; }
git fetch -q upstream master || fail "fetch upstream"
UP=$(git show upstream/master:versions.json | python3 -c 'import json,sys;print(json.load(sys.stdin)["app"])')
LAST=$(cat "$STATE" 2>/dev/null || echo none)
[ "$UP" = "$LAST" ] && { echo "up to date ($UP)"; exit 0; }
echo "upstream $UP (last shipped $LAST)"
[ -z "$(git status --porcelain --ignore-submodules)" ] || fail "dirty tree"
git checkout -q undergram
git rebase upstream/master || { git rebase --abort; fail "rebase conflict onto upstream $UP"; }
git config submodule.submodules/TgVoipWebrtc/tgcalls.url https://github.com/TelegramMessenger/tgcalls.git
git submodule sync -q --recursive && git submodule update -q --init --recursive || fail "submodules"
git submodule foreach -q --recursive 'git lfs pull 2>/dev/null; true'
BN=$(undergram/scripts/fl-ruby undergram/scripts/asc.rb next-build) || fail "next build number"
undergram/scripts/build.sh ipa "$BN" >> "$LOG" 2>&1 || fail "build $UP ($BN)"
undergram/scripts/fl-ruby undergram/scripts/asc.rb upload "$HOME/.cache/undergram/artifacts/Telegram.ipa" >> "$LOG" 2>&1 || fail "upload"
if [ "${AUTO_SUBMIT:-0}" = 1 ]; then
  undergram/scripts/fl-ruby undergram/scripts/asc.rb submit "$UP" "$BN" >> "$LOG" 2>&1 || fail "submit $UP"
fi
gh repo sync wizbook/undergram -b master -q || true
git push -q --force-with-lease origin undergram || fail "push"
echo "$UP" > "$STATE"; echo "shipped $UP ($BN)"
