# Acknowledgements and third-party notices

DriveStatus links no third-party libraries and vendors no third-party source. There
are no Swift Package dependencies, no CocoaPods, and no Carthage. Everything in this
repository was written for this project.

It does, however, stand on work by other people. This file records what, and under
which terms.

> Not legal advice. If you are distributing a build, or if you change how smartmontools
> is used, get the licensing checked by someone qualified.

## smartmontools — GPL-2.0-or-later

- Copyright © 2002–2022 Bruce Allen, Christian Franke and contributors
- <https://www.smartmontools.org>
- License: GNU General Public License, version 2 or later

The `smartctl` data source runs the `smartctl` binary as a **separate process** and
parses its JSON output. It is an optional fallback used mainly for SATA and USB drives
that the IOKit NVMe path cannot reach.

**DriveStatus does not bundle, link against, copy, or redistribute any part of
smartmontools.** The user installs it themselves, typically with
`brew install smartmontools`, and DriveStatus simply executes whatever is already on
the system. Because the interaction is `exec` and a pipe between two separate programs
rather than linking, this is the same arrangement as any tool that shells out to `git`
or `ffmpeg`, and it does not place DriveStatus itself under the GPL.

> ⚠️ **This changes if you ever bundle `smartctl` inside the `.app`.** Shipping the
> binary means distributing a GPL work, which brings obligations with it — including
> providing corresponding source and licensing terms. It is a tempting shortcut to
> "make it work without Homebrew"; do not take it without reading GPL-2.0 first.

The ATA endurance attribute IDs used in `SMARTCTLDataSource` (231 `SSD_Life_Left`,
202 `Percent_Lifetime_Remain`, 177 `Wear_Leveling_Count`, 233, 173) come from the
knowledge accumulated in smartmontools' `drivedb.h` and its documentation. Those are
facts about hardware rather than copyrightable code, but smartmontools is where the
industry's understanding of them lives, and the credit belongs there.

## Apple IOKit — Apple Public Source License 2.0

- Copyright © 1998–2020 Apple Inc.
- License: APSL 2.0 — <https://opensource.apple.com/apsl/>

`Sources/CNVMeSMART/include/CNVMeSMART.h` includes
`<IOKit/storage/nvme/NVMeSMARTLibExternal.h>` from the macOS SDK. The header carries an
APSL 2.0 notice. It is **included from the installed SDK, not copied into this
repository**, which is ordinary SDK usage under the Xcode licence rather than
redistribution.

One thing *is* transcribed from that header: the three CFPlugIn UUID byte sequences in
`NVMeSMARTDataSource.swift` (`kIONVMeSMARTUserClientTypeID`,
`kIONVMeSMARTInterfaceID`, and `kIOCFPlugInInterfaceID` from `IOCFPlugIn.h`). They are
reproduced because Swift cannot use the C function-like macros that define them. These
are interface identifiers required for interoperability — the numeric equivalent of an
API name — and are noted here for provenance rather than because attribution is owed.

## NVM Express specification

- <https://nvmexpress.org/specifications/>

The meaning of the SMART / Health Information log fields comes from the NVMe
specification: `PERCENTAGE_USED` as consumed endurance, the composite temperature being
reported in **Kelvin**, and data units counting **512,000 bytes** each. A published
industry standard, cited here so the magic numbers in the code are traceable.

## Swift, Swift Testing and Swift Package Manager

- Copyright © Apple Inc. and the Swift project authors
- <https://swift.org>
- License: Apache 2.0 with the Runtime Library Exception

Used as the language, test framework and build system. The Runtime Library Exception
exists precisely so that shipping a compiled Swift binary carries no attribution
requirement; this entry is a courtesy.

## SF Symbols

The interface uses SF Symbols. These are **not** open source: Apple licenses them for
use on Apple platforms only, and they may not be modified or redistributed as an asset
library. Nothing here needs to change, but anyone forking this project onto a
non-Apple platform will need different icons.

## Development tooling

Not part of the shipped app and not a dependency of the build, listed only so the
history is reproducible:

- **CocoaPods `xcodeproj`** (MIT) — used once, locally, to add the local Swift package
  reference and adjust build settings in `DriveStatus.xcodeproj`. It contributed no
  code to this repository.

## A note on licensing this project

This repository currently has **no LICENSE file**, which means that by default nobody
has permission to use, copy, or modify it — "public on GitHub" is not the same as
"open source". Adding a licence is a required step before publishing.

Nothing above constrains that choice. Since no GPL code is linked or distributed, a
permissive licence such as **MIT** or **Apache-2.0** is available; Apache-2.0
additionally grants patent rights and is the more cautious option for anything
touching hardware interfaces.
