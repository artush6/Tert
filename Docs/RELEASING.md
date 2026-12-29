# Releasing

How a new version gets from this repository to people's Macs. `Tools/release.sh` does the work.

## Each version

1. In `project.yml`, raise `CFBundleShortVersionString` (what people see) and `CFBundleVersion` (a whole number, one higher). Run `xcodegen generate`.
2. In `CHANGELOG.md`, give the version its date, as in `## 1.4.0 (2026-12-29)`. That section becomes the release notes.
3. Run the tests, then `Tools/release.sh`. Open `Build/Tert.dmg` and try the app from it.
4. Merge into `main`, push, and publish right away:

```sh
Tools/release.sh --publish
```

**Publish directly after pushing.** Installed copies read the version on `main`. In between, they offer a download that is still the old one.

5. Add the version to the website's `src/app/changelog/changes.ts`. Its download link needs no change.

The script stops when something is uncommitted or unpushed, the version is already released, or the changelog has no date for it. The first run asks for permission to control Finder, which arranges the window of the disk image.

## Notarization, once

Without it, macOS says it can't verify Tert and people have to allow it in Privacy & Security. It needs the Apple Developer Program, which is paid yearly. One certificate and one profile work for all your apps.

1. Join at https://developer.apple.com/programs/.
2. In Xcode, open Settings → Accounts → Manage Certificates and add a **Developer ID Application** certificate. `security find-identity -v -p codesigning` shows its full name.
3. At https://account.apple.com, create an app-specific password. Then save a profile in the keychain. It asks for the password, so that isn't kept in a file:

```sh
xcrun notarytool store-credentials notary --apple-id <your Apple ID> --team-id <your team ID>
```

4. Set both names before running the script, for example in `~/.zshrc`:

```sh
export TERT_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
export TERT_NOTARY_PROFILE=notary
```

If Apple refuses the app, `xcrun notarytool log <submission id> --keychain-profile notary` says why. This part of the script hasn't run yet, because there is no certificate.
