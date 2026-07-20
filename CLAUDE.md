# DriveStatus

A macOS app that scans physical drives and reports their health. The headline feature is the
**SSD lifetime indicator**: a single number from **100% (new) down to 0% (rated endurance consumed)**.
Everything else — temperature, power-on hours, bytes written, error counters — is secondary detail.

## Architecture: MVVM + R (Router)

Pure SwiftUI. No storyboards, no XIBs, no AppKit view controllers, no third-party dependencies.

| Layer | Lives in | Rules |
| --- | --- | --- |
| **Model** | `DriveHealthKit` package | Immutable `Sendable` value types. No UI, no formatting decisions that belong to views. |
| **View** | `DriveStatus/Features/*/Views` | SwiftUI only. Renders state and forwards intent. No business logic, no direct service access, no `Task` that talks to a service. |
| **ViewModel** | `DriveStatus/Features/*` | `@MainActor @Observable` classes. Own screen state, call services through protocols, expose display-ready values. Must not import SwiftUI. |
| **Router** | `DriveStatus/Routing` | Owns all navigation state (selection, sheets, destinations). Views ask the router to navigate; they never construct destination views' dependencies themselves. |
| **Service** | `DriveHealthKit` package | All drive access. See the module boundary rule below. |

`AppEnvironment` is the composition root: it builds services and view models, and is injected into the
view tree once from `DriveStatusApp`.

### The module boundary rule (important)

All drive inspection lives in the local Swift package `DriveHealthKit/`. The app target depends on the
package and **cannot reach its implementations** — that isolation is enforced by the compiler, not by
convention.

Exactly these are `public`:

- The domain models (`DriveHealth`, `DriveIdentity`, `DriveLifetime`, `DriveMetric`,
  `DriveMetricValue`, `DriveHealthStatus`, `DriveConnection`, `DriveHealthError`)
- The `DriveHealthProviding` protocol
- `DriveHealthService`, the single entry point
- `DriveDataSourceKind`, so the debug UI can name a source

Every data source (`NVMeSMARTDataSource`, `SMARTCTLDataSource`, `IORegistryDataSource`,
`SimulatedDataSource`) is `internal`. The `CNVMeSMART` C shim is a target but **not a product**, so
IOKit types cannot leak into the app even by accident. When adding a source, do not widen its access
level — register it in `DriveHealthService` instead.

## Data sources

Four interchangeable sources implement the same internal protocol. `DriveDataSourceKind.automatic`
consults **every** available source and merges the results, deduplicating by serial number and then
BSD name, keeping whichever reading knows the endurance and filling its gaps from the others.

It must not stop at the first source that returns something. The mechanisms see *different
hardware*: the NVMe path matches only drives advertising `NVMe SMART Capable`, which on most Macs is
the internal SSD alone. Stopping there hid every external drive on the machine — the fallback chain
answered "which source works here" when the question is "which drives exist".

The debug source picker (Settings) exists to compare sources during development and is expected to
be removed once one proves sufficient.

| Source | Mechanism | Lifetime data | Notes |
| --- | --- | --- | --- |
| `nvmeSMART` | `IONVMeSMARTInterface` via IOKit CFPlugIn | Yes | **Preferred.** No privileges, no external binary. Match IORegistry services on the `NVMe SMART Capable` property, then `SMARTReadData` / `GetIdentifyData`. |
| `smartctl` | Shells out to `smartctl --json` | Yes | Covers SATA and USB enclosures that IOKit's NVMe path does not. Requires smartmontools, which most users lack. Fallback only. |
| `ioRegistry` | IORegistry properties | No | Enumeration only — model, serial, capacity, bus. Used so the UI can still list drives when no SMART data is available. |
| `simulated` | Hard-coded fixtures | Yes | Drives at healthy/warning/critical levels for UI work, previews, and tests. |

### Research notes worth keeping

- `NVMeSMARTLibExternal.h` ships in the macOS SDK but is **absent from IOKit's module map**, so Swift
  cannot see `IONVMeSMARTInterface`. The `CNVMeSMART` C target exists solely to include that header.
  (`ATASMARTLib.h` *is* in the module map, so SATA would not need a shim.)
- Reading NVMe SMART needs **no root and no entitlement**, but it does need the **App Sandbox off** —
  `IOCreatePlugInInterfaceForService` opens a user client that the sandbox denies.
- `NVMeSMARTData.TEMPERATURE` is **Kelvin**; `smartctl --json` reports **Celsius**. Convert at the source
  boundary so models always carry Celsius.
- NVMe `PERCENTAGE_USED` may legitimately exceed 100 on a worn drive; clamp remaining to `0...100`.
- **The NVMe SMART user client is exclusive.** A second `IOCreatePlugInInterfaceForService` while one
  is open fails outright rather than queueing. Actor isolation is *not* enough to prevent this, because
  actors are reentrant and a second `scanDrives()` can start while the first is suspended at an `await`.
  `DriveHealthService` therefore coalesces overlapping scans onto one shared `Task`. Live tests are
  `.serialized` for the same reason. This was found by a flaky test, not by reading the docs.
- On macOS, `smartctl --scan` returns IORegistry paths rather than `/dev/diskN`. Both work as arguments.
- ATA/SATA has no normalized endurance field. Read attributes 231 (`SSD_Life_Left`), 202
  (`Percent_Lifetime_Remain`), 177 (`Wear_Leveling_Count`), 233 or 173 and use the *normalized*
  value, which counts down from 100. **Attribute IDs are not unique across vendors** — 231 is
  `Temperature_Celsius` on Seagate, and 173 is `Average_Block-Erase_Count` on Micron — so the
  reported attribute *name* must also look like endurance before the value is believed. Without
  that gate a mechanical drive reports its temperature as a lifetime percentage. Spinning disks are
  skipped outright via a non-zero `rotation_rate`.
- **`smartctl` needs a timeout and a null stderr.** It can block indefinitely on a flaky USB bridge,
  and an unread `Pipe` on stderr deadlocks the pair once the child fills the buffer (~64 KB, which
  per-attribute warnings reach): the child blocks writing stderr while the parent blocks reading
  stdout. `CommandRunner` uses `FileHandle.nullDevice` and signals by pid after a deadline.

## Conventions

- Swift 6.2, strict concurrency, Swift Concurrency over GCD, `async`/`await` over completion handlers.
- Strictest possible access control. `internal` is the default; use `private` for implementation detail;
  use `public` only for the package surface listed above. Extensions stay non-public — mark individual
  members `public` where required.
- Document every `public` type and method with DocC (`///`). Document every parameter of a public
  function. Do **not** document protocol requirement implementations or self-evident API.
- New Swift files carry `Created by Max Lutsky.` in the header.
- Testing uses **Swift Testing only** (`@Test`, `#expect`). Never XCTest.
- **All user-facing text lives in a String Catalog** — the app's in
  `DriveStatus/Localizable.xcstrings`, the package's in
  `DriveHealthKit/Sources/DriveHealthKit/Resources/Localizable.xcstrings` (always with
  `bundle: .module`). See `.claude/skills/localized-strings/SKILL.md` before adding any text.
- Blocking IOKit and `Process` work runs off the main actor; view models stay `@MainActor`.

## Build and test

```sh
# Package logic (fast, no Xcode needed)
cd DriveHealthKit && swift test

# App
xcodebuild -project DriveStatus.xcodeproj -scheme DriveStatus -destination 'platform=macOS' build

# String Catalogs match the strings the compiler actually extracts
python3 Scripts/verify-strings.py
```

The app target sets `ENABLE_APP_SANDBOX = NO`. This is required for IOKit SMART access and is why
DriveStatus is distributed as a direct download rather than through the Mac App Store.
