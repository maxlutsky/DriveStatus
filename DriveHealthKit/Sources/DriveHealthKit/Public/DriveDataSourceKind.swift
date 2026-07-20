//
//  DriveDataSourceKind.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Identifies which mechanism was used, or should be used, to read drive health.
///
/// This exists so the debug source picker can name and select a mechanism. The
/// implementations themselves stay private to the package — selecting a kind is
/// the only control the app has over how data is obtained.
public enum DriveDataSourceKind: String, Sendable, Hashable, CaseIterable, Identifiable {
    /// Try each real source in order of preference and use the first that works.
    case automatic

    /// Read the NVMe SMART log directly through IOKit. Preferred: needs no
    /// privileges and no external tools.
    case nvmeSMART

    /// Shell out to `smartctl`. Covers SATA and USB drives the NVMe path misses,
    /// but requires smartmontools to be installed.
    case smartctl

    /// Enumerate drives from IORegistry properties alone. Reports no endurance
    /// data, so it exists to keep the list populated when nothing else works.
    case ioRegistry

    /// Fixed sample drives for previews, tests, and interface work.
    case simulated

    public var id: String { rawValue }

    /// Every mechanism that can be selected directly, excluding ``automatic``.
    ///
    /// Listed in the order they are offered in the interface. This is not the
    /// order ``automatic`` falls back through — that sequence lives in the
    /// service and deliberately omits ``simulated``.
    public static let concreteSources: [DriveDataSourceKind] = [
        .nvmeSMART, .smartctl, .ioRegistry, .simulated
    ]

    /// Name suitable for display in the interface.
    public var displayName: String {
        switch self {
        case .automatic:
            String(localized: "Automatic", bundle: .module, comment: "Data source name")
        case .nvmeSMART:
            String(localized: "IOKit NVMe SMART", bundle: .module, comment: "Data source name")
        case .smartctl:
            String(localized: "smartctl", bundle: .module, comment: "Data source name, a command-line tool")
        case .ioRegistry:
            String(localized: "IORegistry", bundle: .module, comment: "Data source name")
        case .simulated:
            String(localized: "Simulated", bundle: .module, comment: "Data source name")
        }
    }

    /// One-line explanation of the trade-off this source makes.
    public var summary: String {
        switch self {
        case .automatic:
            String(
                localized: "Use the best source available on this Mac.",
                bundle: .module,
                comment: "Data source description"
            )
        case .nvmeSMART:
            String(
                localized: "Reads NVMe SMART logs directly. No privileges required.",
                bundle: .module,
                comment: "Data source description"
            )
        case .smartctl:
            String(
                localized: "Uses smartmontools. Also covers SATA and USB drives.",
                bundle: .module,
                comment: "Data source description"
            )
        case .ioRegistry:
            String(
                localized: "Lists drives only. No lifetime data.",
                bundle: .module,
                comment: "Data source description"
            )
        case .simulated:
            String(
                localized: "Sample drives at various health levels.",
                bundle: .module,
                comment: "Data source description"
            )
        }
    }
}
