//
//  DriveIdentity.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Identifying information about a physical drive.
public struct DriveIdentity: Sendable, Hashable, Identifiable {
    public let id: String
    public let modelName: String
    public let serialNumber: String?
    public let firmwareRevision: String?

    /// The BSD device name, such as `disk0`, when the drive is mapped to one.
    public let bsdName: String?

    public let capacityBytes: Int64?
    public let connection: DriveConnection

    /// The storage medium, which is frequently ``DriveMedium/unknown`` for
    /// drives behind a USB bridge.
    public let medium: DriveMedium

    public let isInternal: Bool

    /// Creates a drive identity.
    ///
    /// Every field is trimmed, and anything left empty becomes `nil`, so that a
    /// drive reporting a blank serial does not end up sharing an identity with
    /// every other drive that does the same.
    ///
    /// The ``id`` is the first of serial number, BSD name, or model that
    /// survives that normalization. A drive that reports a serial keeps the same
    /// identity across rescans and across data sources; one that does not falls
    /// back to a BSD name, which the system may reassign across reboots and
    /// reconnections.
    ///
    /// - Parameters:
    ///   - modelName: Marketing or controller model string, such as `APPLE SSD AP0512R`.
    ///   - serialNumber: Manufacturer serial number, or `nil` when unavailable.
    ///   - firmwareRevision: Controller firmware version, or `nil` when unavailable.
    ///   - bsdName: BSD device name such as `disk0`, or `nil` when the drive exposes none.
    ///   - capacityBytes: Total capacity in bytes, or `nil` when unavailable.
    ///   - connection: The bus the drive is attached through.
    ///   - medium: The storage medium, when the drive reports one.
    ///   - isInternal: Whether the drive is built into the machine rather than external.
    public init(
        modelName: String,
        serialNumber: String? = nil,
        firmwareRevision: String? = nil,
        bsdName: String? = nil,
        capacityBytes: Int64? = nil,
        connection: DriveConnection = .unknown,
        medium: DriveMedium = .unknown,
        isInternal: Bool = true
    ) {
        func normalized(_ value: String?) -> String? {
            guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !trimmed.isEmpty
            else { return nil }
            return trimmed
        }

        self.modelName = normalized(modelName) ?? modelName
        self.serialNumber = normalized(serialNumber)
        self.firmwareRevision = normalized(firmwareRevision)
        self.bsdName = normalized(bsdName)
        self.capacityBytes = capacityBytes
        self.connection = connection
        self.medium = medium
        self.isInternal = isInternal
        self.id = self.serialNumber ?? self.bsdName ?? self.modelName
    }

    /// Capacity rendered for display, such as `500 GB`, or `nil` when the
    /// capacity is unknown.
    public var formattedCapacity: String? {
        guard let capacityBytes else { return nil }
        return capacityBytes.formatted(.byteCount(style: .file))
    }
}
