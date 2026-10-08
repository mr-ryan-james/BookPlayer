# BookPlayer on RyAi

This checkout is Ryan's fork of [TortugaPower/BookPlayer](https://github.com/TortugaPower/BookPlayer), on `ryai/device-setup`, based on upstream `develop` commit `9b2d6787b68f963177667d6edb078977a05a88ec`. Origin is [mr-ryan-james/BookPlayer](https://github.com/mr-ryan-james/BookPlayer). GPLv3 and upstream attribution remain in place.

## Local configuration

`BuildConfiguration/Debug.xcconfig` was created from the upstream template and is ignored by Git. It selects RYANS TECHNOLOGY LLC (`TW5TFWL2UD`) and bundle ID `technology.ryans.bookplayer.ryai`. The matching App Group is `group.technology.ryans.bookplayer.ryai.files`; it is required for the database, library files, and artwork. Use the upstream `BookPlayer-NoCarPlay` entitlements unless explicitly configuring CarPlay.

Debug targets use automatic signing without fixed provisioning profile names. The iPhone app displays `BookPlayer RyAi`, while retaining the `BookPlayer.app` product and executable name. Release configuration retains its original signing settings and display name.

The backend host is `localhost`; the Sentry and RevenueCat entries initially retain the upstream template placeholders. No real service credentials have been added. Account, purchases, and cloud services require their own valid configuration; offline import and playback are the first milestone.

The project uses Swift 5 language mode and requires iOS 18 or later. Upstream CI uses Xcode 26.4. This Mac has stable Xcode 27.0 (`27A266a`), with Swift 6.4. RyAi is an iPhone 16 Pro running iOS 26.6.2, UDID `00008140-000275D90213001C`, connected by cable with pairing and Developer Mode enabled.

## Build and run

Open `BookPlayer.xcodeproj`, choose scheme **BookPlayer**, configuration **Debug**, and destination **RyAi**. Keep the phone connected and unlocked. Signing uses the existing Apple account and development identity in Xcode.

From Terminal:

```sh
cd /Users/ryanpfister/Dev/BookPlayer-RyAi
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

xcodebuild -resolvePackageDependencies \
  -project BookPlayer.xcodeproj -scheme BookPlayer \
  -onlyUsePackageVersionsFromResolvedFile \
  -clonedSourcePackagesDirPath build/SourcePackages

xcodebuild -project BookPlayer.xcodeproj -scheme BookPlayer \
  -configuration Debug \
  -destination 'platform=iOS,id=00008140-000275D90213001C' \
  -derivedDataPath build/DerivedData \
  -clonedSourcePackagesDirPath build/SourcePackages \
  -disableAutomaticPackageResolution \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build

xcrun devicectl device install app \
  --device 00008140-000275D90213001C \
  build/DerivedData/Build/Products/Debug-iphoneos/BookPlayer.app

xcrun devicectl device process launch \
  --device 00008140-000275D90213001C technology.ryans.bookplayer.ryai
```

The upstream scheme includes the shared framework, phone widgets, Siri intents, share extension, Watch app, and Watch widgets. Dependency versions are retained from `Package.resolved`. SwiftLint is an optional build tool; the upstream script reports a warning if it is absent. Sourcery is only needed when regenerating mocks.

## Verification evidence

Build, installation, launch, device checks, and screenshots are kept locally under ignored `build/ryai-evidence/`. `media/RyAi-Playback-Test.m4b` is a newly generated, quiet, 120-second synthetic audio fixture; it is unrelated to existing audiobook files.

Verified on RyAi on 2026-10-08: the signed device build succeeded, installation succeeded, the app opened its Library interface, the import screen accepted the synthetic M4B, playback advanced its elapsed time, pause worked, and Settings/Library navigation worked. The app stayed alive during these checks. The synthetic fixture remains in this development app; existing audiobook files were not changed by these checks.

All companion targets built and were retained, but Apple Watch operation itself was not tested. Logs contain nonfatal upstream diagnostics: template Sentry DSN configuration, CoreData model matching, and Xcode Siri natural-language artifact generation. No real backend, subscription, or cloud-service credentials are configured. Setup commits remain local; no development changes are pushed and no upstream pull request is created.

## iCloud import recovery

Imported audio is copied into this app's private `Documents/Processed` folder. Once import finishes, deleting the external iCloud original does not delete that private copy. Playback uses the local relative path rather than an iCloud bookmark. An unavailable local file already produces a recovery alert; re-importing the same filename restores the existing book and keeps its saved listening progress.

Copy failures during initial import, repair, or temporary-file staging now report a recoverable error instead of terminating the app. Failed files are excluded from new library entries, remaining files continue, and successfully imported files remain available. Missing or invalid archives also report a failure. External archive originals are retained. Recovery requires another available copy if the original was deleted before import finished.

On 2026-10-08, 17 selected tests passed on a new, isolated iOS 26.5 simulator: `ImportOperationTests`, `ImportCoordinatorTests`, and `LibraryServiceReloadChaptersTests`. These include deleting an external source after import, deleting it as copying starts, failed temporary staging, an unavailable archive, and successful/failed repair with saved progress. Final evidence is in `build/ryai-evidence/import-recovery-final-tests.xcresult`. On RyAi, importing a controlled nonexistent filename displayed readable retry instructions, OK returned to Library, and the synthetic audio could still play and pause. Both pre-existing library files remained present. Tests use controlled local files; they do not delete existing books or a live iCloud original. These suites clear their test app's storage, so run them only on an isolated simulator, never RyAi.

## Custom icon

The iPhone application's Debug, Release, and Beta configurations use the generated `BookPlayerRyAi` app icon: an illuminated open book with blue-and-gold headphones. The Settings icon picker uses a matching preview. The 1024 × 1024 icon is opaque; iOS supplies its corner mask. Original upstream icons remain available.

Artwork and the full built-in imagegen prompt are recorded in `Artwork/RyAi-icon-prompt.md`. The updated app built, installed, and launched on RyAi. Apple's device icon service returned the actual new icon with `Is Placeholder = false`; the Settings preview also loaded correctly. Evidence includes `build/ryai-evidence/installed-ryai-icon.png` and `ryai-icon-settings-preview.png`.
