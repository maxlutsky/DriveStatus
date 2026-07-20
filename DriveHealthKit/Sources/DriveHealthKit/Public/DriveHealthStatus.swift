//
//  DriveHealthStatus.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Overall condition of a drive, derived from its endurance and error counters.
public enum DriveHealthStatus: String, Sendable, Hashable, CaseIterable {
    /// No health data could be read; the drive was only enumerated.
    case unknown

    /// Normal wear, no error indicators.
    case healthy

    /// Worth watching: endurance is running low or the drive has logged errors.
    case warning

    /// Act now: endurance is effectively gone, spare blocks are depleted, or the
    /// controller has raised a critical warning.
    case critical

    /// Name suitable for display in the interface.
    public var displayName: String {
        switch self {
        case .unknown:
            String(localized: "Unknown", bundle: .module, comment: "Drive health status")
        case .healthy:
            String(localized: "Healthy", bundle: .module, comment: "Drive health status")
        case .warning:
            String(localized: "Warning", bundle: .module, comment: "Drive health status")
        case .critical:
            String(localized: "Critical", bundle: .module, comment: "Drive health status")
        }
    }

    /// Relative seriousness, used to sort the worst drives to the top of a list.
    ///
    /// ``unknown`` deliberately sorts below ``healthy``: a drive that reports
    /// nothing is less interesting than one reporting good health.
    public var severity: Int {
        switch self {
        case .unknown: 0
        case .healthy: 1
        case .warning: 2
        case .critical: 3
        }
    }
}

extension DriveHealthStatus {
    /// Endurance at or below this percentage is treated as ``critical``.
    public static let criticalRemainingThreshold = 5

    /// Endurance at or below this percentage is treated as ``warning``.
    public static let warningRemainingThreshold = 20

    /// Derives an overall status from a drive's endurance and error indicators.
    ///
    /// Hardware failure signals outrank wear: a controller critical warning or a
    /// depleted spare pool yields ``critical`` no matter how much endurance is
    /// nominally left.
    ///
    /// - Parameters:
    ///   - lifetime: Endurance reading, or `nil` when the drive reports none.
    ///   - criticalWarning: The NVMe critical warning bitfield; any non-zero value is a failure signal.
    ///   - mediaErrors: Count of unrecovered data integrity errors.
    /// - Returns: The status to display for the drive.
    public static func evaluate(
        lifetime: DriveLifetime?,
        criticalWarning: UInt8 = 0,
        mediaErrors: UInt64 = 0
    ) -> DriveHealthStatus {
        if criticalWarning != 0 { return .critical }
        if let lifetime, lifetime.isSpareDepleted { return .critical }

        guard let lifetime else {
            return mediaErrors > 0 ? .warning : .unknown
        }

        if lifetime.remainingPercentage <= criticalRemainingThreshold { return .critical }
        if lifetime.remainingPercentage <= warningRemainingThreshold { return .warning }
        return mediaErrors > 0 ? .warning : .healthy
    }
}
