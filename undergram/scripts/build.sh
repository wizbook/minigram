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
  V=~/.cache/undergram/verify; rm -rf "$V"; mkdir -p "$V"
  python3 undergram/scripts/fake-profiles.py "$ROOT" "$V/signing/profiles" >/dev/null
  cp -R build-system/fake-codesigning/certs "$V/signing/certs"
  SIGN="$V/signing"; CONF=release_arm64; CACHE="$V/bazel-cache"; ROOTARG=(--bazelUserRoot "$V/bazel-root")
  EXTRA=(--outputBuildArtifactsPath "$V/artifacts")
else
  # headless signing: the dedicated keychain (password in ~/.config/undergram/signing), never the login one
  security unlock-keychain -p "$(cat "$CFG/signing/keychain-pass")" ~/Library/Keychains/undergram.keychain-db
  security set-keychain-settings ~/Library/Keychains/undergram.keychain-db
  SIGN="$CFG/codesigning"; CONF=release_arm64; EXTRA=(--outputBuildArtifactsPath "$HOME/.cache/undergram/artifacts")
fi
python3 build-system/Make/Make.py --bazel ~/.local/bin/bazel-9.2.0 --overrideXcodeVersion \
  --cacheDir "$CACHE" ${ROOTARG[@]+"${ROOTARG[@]}"} build \
  --configurationPath "$CONFIG" --codesigningInformationPath "$SIGN" \
  --configuration "$CONF" --buildNumber "$BN" ${EXTRA[@]+"${EXTRA[@]}"}
