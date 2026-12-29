# Releasing Auto Clicker

## First upload

The local project needs to be committed and pushed to
[`oyjt/auto-clicker`](https://github.com/oyjt/auto-clicker), including
`.github/workflows/release.yml`. This guide assumes the default branch is `main`.
For an empty remote repository and a local directory without Git history:

```sh
git init -b main
git remote add origin https://github.com/oyjt/auto-clicker.git
git add .
git diff --cached --stat
git commit -m "Initial import"
git push -u origin main
```

Review staged files before committing. If the remote already contains commits,
clone it and copy the project into that checkout instead of overwriting history.
GitHub Actions must be enabled for the repository. Organization or repository
policies must allow the workflow's `contents: write` permission.

## Record changes

Record each user-visible change under `## [Unreleased]` in Simplified Chinese
and English, one matching bullet per language in the same order. Before release,
move both lists to a dated section and leave Unreleased available for future work.

```markdown
## [Unreleased]

## [1.8.0] - YYYY-MM-DD

### 改进

- 缩小位置编辑窗口。

### Changes

- Made the target editor more compact.
```

From 1.5.0 onward, the extractor requires both headings in this order, matching
bullet counts and text in each language. Review translations for equivalent
meaning. Earlier versions retain their original format.

The app reads the bundled changelog offline. Keep newest versions first and
use one line per item. From 1.10.2, start new bullets with `新增：`, `优化：` or `修复：` and
the matching `Added: `, `Improved: ` or `Fixed: ` for the update sheet badges.

Use exactly one nonempty section per version. Version numbers use three numeric
components (`X.Y.Z`); tags add a `v` prefix (`vX.Y.Z`). Suffixes such as `-beta.1`
are not currently supported. GitHub's pre-release checkbox is supported with a
numeric version tag. The initial `1.0.0` entry is prepared for the first release.

## DMG layout

Install the packaging tool once per checkout with Python 3.11 or later.
It writes Finder metadata without launching Finder and is not bundled with the app.

```sh
python3 -m venv .build/dmg-tools
.build/dmg-tools/bin/pip install dmgbuild==2.0.0
```

Keep the icon centers in `scripts/dmg-settings.py` aligned with the arrow in
`Resources/DMGBackground.tiff` (560 × 307 pt, standard and Retina scales).
Mount the image and check that Applications links to `/Applications`.

## Publish a release

1. Update and commit `CHANGELOG.md`. For local builds to show the same version,
   also update `CFBundleShortVersionString` and `CFBundleVersion` in
   `Resources/Info.plist`. Release builds override these from the tag and workflow
   run number without changing the source plist.
2. Test and package locally (replace `1.0.0` with the intended version):

   ```sh
   python3 scripts/test-release-notes.py
   DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" \
   swift test --disable-sandbox --cache-path .build/cache \
     --config-path .build/config --security-path .build/security
   ./scripts/package-dmg.sh 1.0.0
   ```

3. Push the release commit to GitHub. From that clean checkout, run the following
   command with the intended version. The validation must succeed before GitHub
   creates the release. The published-event workflow can only block packaging
   and uploads after publication, so use this command for the preflight check.

   ```sh
   version=1.8.0
   notes=$(python3 scripts/release-notes.py "$version") &&
     gh release create "v$version" --target "$(git rev-parse HEAD)" \
       --title "Auto Clicker v$version" --notes "$notes"
   ```

4. The **Release DMG** workflow starts on
   [`release: published`](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#release).
   It does not run for an unpublished draft or a tag push alone.
5. Wait for the workflow to finish and confirm these assets appear on the Release:

   - `AutoClicker-1.0.0-universal.dmg`
   - `AutoClicker-1.0.0-universal.dmg.sha256`
   - `AutoClicker-1.0.0-release-notes.md`

The workflow checks out the release tag, runs Swift and release-note tests, builds
both `arm64` and `x86_64`, verifies the app signature and DMG, and uploads the
assets using the built-in token. It preserves the Release's existing description.
It does not commit changes or create another Release. Downloads become available
only after the workflow finishes, even though the Release is already published.

## Failed runs and retries

Check the **Actions → Release DMG** logs. A missing changelog entry or invalid tag
fails before compilation. Fix source issues in a new release commit/tag; rerunning
an old Release still builds its original tagged commit.

For temporary runner/network failures, rerun the failed job. Existing release
assets are never automatically overwritten. If an upload partially succeeded,
download and verify the existing assets, then upload only the missing ones, or
remove those generated assets explicitly before rerunning. If [immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases)
are enabled, publishing locks the Release and prevents this post-publication
upload workflow; disable that setting for this workflow or use a draft-first
release process instead.

## Signing and manual checks

Local test builds and the default GitHub workflow use ad-hoc signing. For a
notarized release, use the local workflow below **before publishing**. Set the
GitHub Actions repository variable `LOCAL_NOTARIZED_RELEASE` to `true` to skip
the ad-hoc upload job. Keep it set while distributing notarized builds.

Install a Developer ID Application certificate with its private key in Keychain.
Use the exact identity shown by the first command. Store credentials interactively
once using an Apple ID, app-specific password and team ID. Never commit credentials.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
security find-identity -v -p codesigning
xcrun notarytool store-credentials AutoClicker
version=1.9.0  # replace with the documented release version
DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=AutoClicker ./scripts/package-dmg.sh "$version"
```

The script signs the hardened app and DMG with secure timestamps, submits the
DMG including its app to Apple, waits, staples the ticket to the DMG, checks
Gatekeeper and computes the final checksum. Stop on any failure. For rejection
details use `xcrun notarytool log SUBMISSION_ID --keychain-profile AutoClicker`.
After a successful run, attach the three matching files from `build/notarized/`
to a draft release for the tested commit. Use the Markdown attachment as the
release body. Verify the files before publishing. Never mix in assets from
the parent build directory.

Before distributing, install the DMG on a Mac and verify Accessibility approval,
global shortcuts, pause/resume, multi-display positioning and actual mouse clicks
in a harmless target app. The packaging workflow checks both architectures but
does not run the app on Intel hardware. In-app automatic updates are not included.
