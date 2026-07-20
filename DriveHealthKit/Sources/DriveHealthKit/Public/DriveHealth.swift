//
//  DriveHealth.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// A complete health reading for one physical drive.
public struct DriveHealth: Sendable, Hashable, Identifiable {
    public let identity: DriveIdentity

    /// Remaining endurance, or `nil` when the drive or the active source does
    /// not report it.
    public let lifetime: DriveLifetime?

    public let status: DriveHealthStatus

    /// Secondary readings such as temperature and power-on hours, in the order
    /// they should be displayed.
    public let metrics: [DriveMetric]

    /// Which mechanism produced this reading, shown while the debug source
    /// picker is in place.
    public let providedBy: DriveDataSourceKind

    public var id: String { identity.id }

    /// Creates a health reading.
    ///
    /// - Parameters:
    ///   - identity: Identifying information for the drive.
    ///   - lifetime: Remaining endurance, or `nil` when unreported.
    ///   - status: Overall condition, normally produced by ``DriveHealthStatus/evaluate(lifetime:criticalWarning:mediaErrors:)``.
    ///   - metrics: Secondary readings, in display order.
    ///   - providedBy: The mechanism that produced this reading.
    public init(
        identity: DriveIdentity,
        lifetime: DriveLifetime?,
        status: DriveHealthStatus,
        metrics: [DriveMetric] = [],
        providedBy: DriveDataSourceKind
    ) {
        self.identity = identity
        self.lifetime = lifetime
        self.status = status
        self.metrics = metrics
        self.providedBy = providedBy
    }

    /// Returns the reading of a given kind, or `nil` when this drive did not
    /// report one.
    ///
    /// - Parameter kind: The kind of reading to look up.
    /// - Returns: The matching metric, or `nil`.
    public func metric(_ kind: DriveMetric.Kind) -> DriveMetric? {
        metrics.first { $0.kind == kind }
    }

    /// Whether a lifetime percentage is available to display for this drive.
    public var reportsLifetime: Bool {
        lifetime != nil
    }

    /// Readings that currently indicate a fault, such as a non-zero media error
    /// count.
    public var faultingMetrics: [DriveMetric] {
        metrics.filter(\.indicatesFault)
    }
}
