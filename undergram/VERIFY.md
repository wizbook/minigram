# Verify Minigram: reproducible builds

Minigram is reproducible the same way Telegram for iOS is (core.telegram.org/reproducible-builds). You build the App Store binary from this repository yourself, then compare it with the copy Apple ships you. They match file for file, except for the parts that signing and Apple change.

## What you need
- A Mac with Xcode 27.2 and Bazel 9.2.0 (`build-system/Make/Make.py --overrideXcodeVersion` if your Xcode build differs).
- git-lfs, about 90 GB free, about 1.5 hours.
- A decrypted copy of the App Store IPA. Apple encrypts App Store binaries, so this needs a jailbroken device and a decryption tool, the same as for Telegram.

## Build
```
git clone --recursive https://github.com/wizbook/minigram && cd minigram
git checkout minigram-<version>-<build>        # e.g. minigram-13.5-13
git lfs pull
FRESH=1 undergram/scripts/build.sh verify <build>   # e.g. 13
```
`verify` builds `release_arm64` from scratch, with a fresh cache, self-signed fake profiles and the public `undergram/appstore-configuration.json`. The IPA lands in `~/.cache/undergram/verify/artifacts/Telegram.ipa`.

## Compare
```
python3 tools/ipadiff.py ~/.cache/undergram/verify/artifacts/Telegram.ipa <decrypted-appstore.ipa>
```
"Equal" means the binary Apple ships was built from this tag.

## Why paths matter
Third-party CMake builds (SVT-AV1, td, ffmpeg) used to bake the absolute bazel output path, which holds the builder's user name, into `__FILE__` strings. Their build scripts now pass `-ffile-prefix-map`, so any checkout path gives the same binary.

## What can't be checked (same as Telegram)
- Code signatures, which ipadiff ignores.
- App extensions that Apple encrypts (Share, Widget, Notification, Siri), unless you decrypt them too.
- Asset catalogs (`.car`) and `LaunchScreen.nib`, which the App Store reprocesses. They hold no code.

## Release receipts
| Tag | Build | Rebuild vs uploaded IPA |
|---|---|---|
| minigram-13.5-13 | 13 | IPAs are equal (2026-12-29: fresh bazel root, no cache, fake signing, vs the IPA uploaded to App Store Connect) |
