# undergram

Telegram-iOS minus the News tab. App Store name Undergram, bundle `ai.wizbook.undergram`, team L684KXDTQZ. Free, GPLv2.

## Topology
- `master` mirrors TelegramMessenger/Telegram-iOS; branch `undergram` = upstream + our commits, rebased on each release.
- Product diff: `-DTELEGRAM_NEWS_FEED_API` dropped from `submodules/TelegramCore/{BUILD,Package.swift}` (upstream's own park switch).
- Rebrand diff: display name, `Telegram/Telegram-iOS/Telegram.icon`, no alternate Telegram icons (API ToS §2.3, §2.4).
- `scripts/`: `build.sh sim|ipa`, `sync-upstream.sh` (launchd), `asc.rb` (API key), `bundle-ids.rb`, `provision.rb` (Apple ID).
- `fastlane/metadata/`: deliver-format listing; `fastlane/screenshots/` from the simulator.
- `launchd/com.wizbook.undergram.sync.plist`: daily upstream check, symlinked into ~/Library/LaunchAgents.

## Rules
- Secrets stay out of the repo: `~/.config/undergram/configuration.json` (api_id/api_hash), profiles in `~/.config/undergram/codesigning`.
- Keep the diff small: prefer upstream switches over code edits, so rebases stay conflict-free. (2026-12-27)
- `tgcalls` uses a relative submodule URL; forks must point it at TelegramMessenger/tgcalls. (2026-12-27)
- `wallet-engine` needs git-lfs, and Metal shaders need `xcodebuild -downloadComponent MetalToolchain`. (2026-12-27)
- The ASC API has no app groups endpoint; `provision.rb` needs an Apple ID session. (2026-12-27)
- my.telegram.org shows APNs cert slots only for apps created as iOS; others get FCM/WNS only. (2026-12-27, wizphonecheck api_id)
- A Telegram login stays bound to the api_id it signed in with; after an api_id change, log out and back in (APP_PUSH_CERT_MISSING, 2026-12-29).
