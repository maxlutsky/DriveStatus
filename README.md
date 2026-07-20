# DriveStatus

A macOS app that scans the physical drives in your Mac and tells you how much life
your SSDs have left.

The headline number is a single percentage, counting down from **100% on a new drive
to 0% once the manufacturer's rated write endurance has been used up**. Reaching 0%
is not a failure — drives routinely keep working past their rating — but it does mean
the drive is outside its warranty terms and should stop being the only copy of
anything.

Everything else the drive reports (temperature, power-on hours, bytes written, unsafe
shutdowns, media errors) sits underneath as supporting detail.

## Requirements

- macOS 15.7 or later
- Xcode 26 / Swift 6.2 to build
- **The App Sandbox must stay disabled.** Reading SMART data opens an IOKit user
  client that the sandbox denies. This is why DriveStatus is a direct download rather
  than a Mac App Store app.

No root, no helper tool, no kernel extension, and no third-party dependencies.

## How it reads your drives

Four interchangeable mechanisms sit behind one interface. `Automatic` consults every
available one and merges what they find, because they see different hardware — the
NVMe path only matches drives advertising SMART capability, which is usually just the
internal SSD. A debug picker in Settings (`⌘,`) forces a specific mechanism so they can
be compared against the same drives.

| Source | How it works | Reports lifetime? |
| --- | --- | --- |
| **IOKit NVMe SMART** | Reads the NVMe SMART log through `IONVMeSMARTInterface` | Yes |
| **smartctl** | Shells out to smartmontools | Yes |
| **IORegistry** | Reads IORegistry properties | No — lists drives only |
| **Simulated** | Fixed sample drives | Yes |

IOKit is preferred: it needs no privileges and nothing installed. `smartctl` is the
fallback that also reaches SATA and USB drives, but it requires
`brew install smartmontools`, which most people do not have. IORegistry exists so the
list still populates when nothing can read SMART at all.

The debug picker is temporary. Once one source proves sufficient it should go, along
with `SourceSettingsViewModel`.

## Architecture

**MVVM + R (Router)**, pure SwiftUI, no storyboards and no AppKit view controllers.

- **View** — renders state and forwards intent. No business logic, no service access.
- **ViewModel** — `@MainActor @Observable`, owns screen state, never imports SwiftUI.
- **Router** — owns all navigation state, so a selection survives a rescan.
- **AppEnvironment** — the composition root; the only place that knows how the pieces
  fit together.

### The service is a separate module on purpose

All drive inspection lives in the local `DriveHealthKit` package, and the isolation is
enforced by the compiler rather than by convention. Only the domain models, the
`DriveHealthProviding` protocol, `DriveHealthService`, and the source-selection enum
are `public`. Every data source is `internal`, and the `CNVMeSMART` C shim is a build
target but deliberately **not** a package product, so IOKit types cannot leak into the
app even by accident.

The app can choose *which* source to use. It cannot reach *how* any of them work.

```
DriveStatus/            App: views, view models, router, composition root
DriveHealthKit/         Package: models, service, and the four hidden sources
Scripts/                Localization check
.claude/skills/         Project skills
```

## Building and testing

```sh
# Package logic — fast, no Xcode needed
cd DriveHealthKit && swift test

# App
xcodebuild -project DriveStatus.xcodeproj -scheme DriveStatus -destination 'platform=macOS' build
xcodebuild test -project DriveStatus.xcodeproj -scheme DriveStatus -destination 'platform=macOS' -only-testing:DriveStatusTests

# String Catalogs match what the compiler actually extracts
python3 Scripts/verify-strings.py
```

### Packaging a release

```sh
./Scripts/make-dmg.sh          # builds Release and writes dist/DriveStatus-<version>.dmg
```

The resulting image is **not notarised**, and Gatekeeper rejects it on any Mac
other than the one that built it — the message it shows ("damaged and can't be
opened") does not mention signing, which sends most people looking for the wrong
problem. Distributing it properly needs a *Developer ID Application* certificate
rather than the *Apple Development* one automatic signing picks, followed by
`xcrun notarytool submit` and `xcrun stapler staple`. The script prints the exact
commands.

Tests use **Swift Testing** (`@Test`, `#expect`). The live-hardware suite runs against
whatever drive is in the machine and skips itself when a source is unavailable, so it
stays green on a Mac without NVMe or without smartmontools.

## Localization

Every user-facing string lives in a String Catalog — `DriveStatus/Localizable.xcstrings`
for the app, and `DriveHealthKit/Sources/DriveHealthKit/Resources/Localizable.xcstrings`
for the package. `Scripts/verify-strings.py` diffs both against the keys the Swift
compiler extracts and fails on anything missing or left behind by a rename.

See `.claude/skills/localized-strings/SKILL.md` before adding text.

## Notes from building this

A few things that cost time and are easy to hit again:

- `NVMeSMARTLibExternal.h` ships in the macOS SDK but is **missing from IOKit's module
  map**, so Swift cannot see `IONVMeSMARTInterface` at all. The `CNVMeSMART` C target
  exists solely to include that header. (`ATASMARTLib.h` *is* in the module map.)
- **The NVMe SMART user client is exclusive.** A second open while one is held fails
  outright. Actor isolation does not save you, because actors are reentrant and a
  second scan can begin while the first is suspended at an `await` —
  `DriveHealthService` coalesces overlapping scans onto one task.
- `NVMeSMARTData.TEMPERATURE` is in **Kelvin**; `smartctl --json` reports Celsius.
- NVMe `PERCENTAGE_USED` can legitimately exceed 100 on a worn drive, so remaining
  life is clamped to `0...100`.
- On macOS, `smartctl --scan` returns IORegistry paths rather than `/dev/diskN`.
