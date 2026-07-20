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
    public let isInternal: Bool

    /// Creates a drive identity.
    ///
    /// The ``id`` is derived from the first stable value available — serial
    /// number, then BSD name, then model — so that a drive keeps the same
    /// identity across rescans and across data sources.
    ///
    /// - Parameters:
    ///   - modelName: Marketing or controller model string, such as `APPLE SSD AP0512R`.
    ///   - serialNumber: Manufacturer serial number, or `nil` when unavailable.
    ///   - firmwareRevision: Controller firmware version, or `nil` when unavailable.
    ///   - bsdName: BSD device name such as `disk0`, or `nil` when the drive exposes none.
    ///   - capacityBytes: Total capacity in bytes, or `nil` when unavailable.
    ///   - connection: The bus the drive is attached through.
    ///   - isInternal: Whether the drive is built into the machine rather than external.
    public init(
        modelName: String,
        serialNumber: String? = nil,
        firmwareRevision: String? = nil,
        bsdName: String? = nil,
        capacityBytes: Int64? = nil,
        connection: DriveConnection = .unknown,
        isInternal: Bool = true
    ) {
        self.modelName = modelName
        self.serialNumber = serialNumber
        self.firmwareRevision = firmwareRevision
        self.bsdName = bsdName
        self.capacityBytes = capacityBytes
        self.connection = connection
        self.isInternal = isInternal
        self.id = serialNumber ?? bsdName ?? modelName
    }

    /// Capacity rendered for display, such as `500 GB`, or `nil` when the
    /// capacity is unknown.
    public var formattedCapacity: String? {
        guard let capacityBytes else { return nil }
        return capacityBytes.formatted(.byteCount(style: .file))
    }
}
