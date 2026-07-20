//
//  DriveConnection.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// The physical interface a drive is attached through.
public enum DriveConnection: String, Sendable, Hashable, CaseIterable {
    case nvme
    case sata
    case usb
    case thunderbolt
    case sas
    case virtual
    case unknown

    /// Name suitable for display in the interface.
    public var displayName: String {
        switch self {
        case .nvme: "NVMe"
        case .sata: "SATA"
        case .usb: "USB"
        case .thunderbolt: "Thunderbolt"
        case .sas: "SAS"
        case .virtual: "Virtual"
        case .unknown: "Unknown"
        }
    }

    /// Creates a connection from a raw IOKit or `smartctl` protocol string.
    ///
    /// Unrecognised values map to ``unknown`` rather than failing, because the
    /// string comes from hardware that may describe itself in unexpected ways.
    ///
    /// - Parameter rawDescription: A bus description such as `"Apple Fabric"`,
    ///   `"PCI-Express"`, `"SATA"`, or `"USB"`.
    public init(rawDescription: String) {
        let normalized = rawDescription.lowercased()
        switch true {
        case normalized.contains("nvme"), normalized.contains("pci"), normalized.contains("apple fabric"):
            self = .nvme
        case normalized.contains("sata"), normalized.contains("ata"):
            self = .sata
        case normalized.contains("usb"):
            self = .usb
        case normalized.contains("thunderbolt"):
            self = .thunderbolt
        case normalized.contains("sas"), normalized.contains("scsi"):
            self = .sas
        case normalized.contains("virtual"), normalized.contains("disk image"):
            self = .virtual
        default:
            self = .unknown
        }
    }
}
