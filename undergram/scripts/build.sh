#!/bin/bash
# Build Undergram. Usage: build.sh sim|ipa [buildNumber]
#   sim -> release_sim_arm64 with self-signed fake profiles (scripts/fake-profiles.py)
#   ipa -> release_arm64 App Store IPA with real profiles in ~/.config/undergram/codesigning
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CFG=~/.config/undergram
MODE=${1:?sim|ipa}; BN=${2:-1}
cd "$ROOT"
if [ "$MODE" = sim ]; then
  python3 undergram/scripts/fake-profiles.py "$ROOT" "$CFG/fake-profiles/profiles" >/dev/null
  SIGN="$CFG/fake-profiles"; CONF=release_sim_arm64; EXTRA=()
else
  # headless signing: the dedicated keychain (password in ~/.config/undergram/signing), never the login one
  security unlock-keychain -p "$(cat "$CFG/signing/keychain-pass")" ~/Library/Keychains/undergram.keychain-db
  security set-keychain-settings ~/Library/Keychains/undergram.keychain-db
  SIGN="$CFG/codesigning"; CONF=release_arm64; EXTRA=(--outputBuildArtifactsPath "$HOME/.cache/undergram/artifacts")
fi
python3 build-system/Make/Make.py --bazel ~/.local/bin/bazel-9.2.0 --overrideXcodeVersion \
  --cacheDir ~/.cache/undergram/bazel-cache build \
  --configurationPath "$CFG/configuration.json" --codesigningInformationPath "$SIGN" \
  --configuration "$CONF" --buildNumber "$BN" ${EXTRA[@]+"${EXTRA[@]}"}
