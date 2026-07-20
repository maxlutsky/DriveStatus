//
//  DriveDataSourceKind.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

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

    /// The concrete mechanisms, excluding ``automatic``, in the order
    /// ``automatic`` tries them.
    public static var concreteSources: [DriveDataSourceKind] {
        [.nvmeSMART, .smartctl, .ioRegistry, .simulated]
    }

    /// Name suitable for display in the interface.
    public var displayName: String {
        switch self {
        case .automatic: "Automatic"
        case .nvmeSMART: "IOKit NVMe SMART"
        case .smartctl: "smartctl"
        case .ioRegistry: "IORegistry"
        case .simulated: "Simulated"
        }
    }

    /// One-line explanation of the trade-off this source makes.
    public var summary: String {
        switch self {
        case .automatic: "Use the best source available on this Mac."
        case .nvmeSMART: "Reads NVMe SMART logs directly. No privileges required."
        case .smartctl: "Uses smartmontools. Also covers SATA and USB drives."
        case .ioRegistry: "Lists drives only. No lifetime data."
        case .simulated: "Sample drives at various health levels."
        }
    }

    /// Whether this source can report endurance, and therefore a lifetime
    /// percentage, at all.
    public var providesLifetimeData: Bool {
        self != .ioRegistry
    }
}
