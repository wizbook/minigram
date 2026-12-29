#!/bin/bash
# Build Minigram. Usage: build.sh sim|ipa|verify [buildNumber]
#   sim -> release_sim_arm64 with self-signed fake profiles (scripts/fake-profiles.py)
#   ipa -> release_arm64 App Store IPA with real profiles in ~/.config/undergram/codesigning
#   verify -> release_arm64 from scratch (fresh cache + bazel root), fake signing; compare with tools/ipadiff.py (VERIFY.md)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CFG=~/.config/undergram
CONFIG="$ROOT/undergram/appstore-configuration.json"  # public, like build-system/appstore-configuration.json
CACHE=~/.cache/undergram/bazel-cache; ROOTARG=()
MODE=${1:?sim|ipa|verify}; BN=${2:-1}
cd "$ROOT"
if [ "$MODE" = sim ]; then
  python3 undergram/scripts/fake-profiles.py "$ROOT" "$CFG/fake-profiles/profiles" >/dev/null
  SIGN="$CFG/fake-profiles"; CONF=release_sim_arm64; EXTRA=()
elif [ "$MODE" = verify ]; then
  V=~/.cache/undergram/verify; rm -rf "$V/signing" "$V/artifacts"; mkdir -p "$V"  # FRESH=1 to also drop cache + bazel root
  [ "${FRESH:-0}" = 1 ] && { chmod -R u+w "$V" 2>/dev/null; rm -rf "$V"; mkdir -p "$V"; }
  python3 undergram/scripts/fake-profiles.py "$ROOT" "$V/signing/profiles" >/dev/null
  cp -R build-system/fake-codesigning/certs "$V/signing/certs"
  # the fake profiles name build-system/fake-codesigning's self-signed identity: put it in a throwaway keychain
  KC="$V/fake.keychain-db"; security create-keychain -p fake "$KC"; security unlock-keychain -p fake "$KC"
  security set-keychain-settings "$KC"
  security import build-system/fake-codesigning/certs/SelfSigned.p12 -k "$KC" -P "" -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -k fake "$KC" >/dev/null
  security list-keychains -d user -s "$KC" $(security list-keychains -d user | tr -d '"')
  trap 'security delete-keychain "$KC" 2>/dev/null' EXIT
  SIGN="$V/signing"; CONF=release_arm64; CACHE=""; ROOTARG=(--bazelUserRoot "$V/bazel-root")  # no disk cache: from scratch, half the disk
  EXTRA=(--outputBuildArtifactsPath "$V/artifacts")
else
  # headless signing: the dedicated keychain (password in ~/.config/undergram/signing), never the login one
  security unlock-keychain -p "$(cat "$CFG/signing/keychain-pass")" ~/Library/Keychains/undergram.keychain-db
  security set-keychain-settings ~/Library/Keychains/undergram.keychain-db
  SIGN="$CFG/codesigning"; CONF=release_arm64; EXTRA=(--outputBuildArtifactsPath "$HOME/.cache/undergram/artifacts")
fi
python3 build-system/Make/Make.py --bazel ~/.local/bin/bazel-9.2.0 --overrideXcodeVersion \
  ${CACHE:+--cacheDir "$CACHE"} ${ROOTARG[@]+"${ROOTARG[@]}"} build \
  --configurationPath "$CONFIG" --codesigningInformationPath "$SIGN" \
  --configuration "$CONF" --buildNumber "$BN" ${EXTRA[@]+"${EXTRA[@]}"}
