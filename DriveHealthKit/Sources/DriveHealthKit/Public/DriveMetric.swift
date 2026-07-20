//
//  DriveMetric.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// A single secondary reading from a drive, beyond its headline lifetime.
///
/// Metrics are carried as an open-ended list rather than fixed properties so a
/// data source can report whatever it happens to know without every model
/// gaining an optional field.
public struct DriveMetric: Sendable, Hashable, Identifiable {

    /// The kinds of reading a drive can report.
    public enum Kind: String, Sendable, Hashable, CaseIterable, Identifiable {
        case temperature
        case powerOnHours
        case powerCycles
        case unsafeShutdowns
        case dataRead
        case dataWritten
        case mediaErrors
        case errorLogEntries
        case availableSpare

        public var id: String { rawValue }

        /// Label suitable for display in the interface.
        public var title: String {
            switch self {
            case .temperature:
                String(localized: "Temperature", bundle: .module, comment: "Drive metric name")
            case .powerOnHours:
                String(localized: "Power-On Time", bundle: .module, comment: "Drive metric name")
            case .powerCycles:
                String(localized: "Power Cycles", bundle: .module, comment: "Drive metric name")
            case .unsafeShutdowns:
                String(localized: "Unsafe Shutdowns", bundle: .module, comment: "Drive metric name")
            case .dataRead:
                String(localized: "Data Read", bundle: .module, comment: "Drive metric name")
            case .dataWritten:
                String(localized: "Data Written", bundle: .module, comment: "Drive metric name")
            case .mediaErrors:
                String(localized: "Media Errors", bundle: .module, comment: "Drive metric name")
            case .errorLogEntries:
                String(localized: "Error Log Entries", bundle: .module, comment: "Drive metric name")
            case .availableSpare:
                String(localized: "Available Spare", bundle: .module, comment: "Drive metric name")
            }
        }

        /// SF Symbol name representing the metric.
        public var symbolName: String {
            switch self {
            case .temperature: "thermometer.medium"
            case .powerOnHours: "clock"
            case .powerCycles: "power"
            case .unsafeShutdowns: "bolt.trianglebadge.exclamationmark"
            case .dataRead: "arrow.down.circle"
            case .dataWritten: "arrow.up.circle"
            case .mediaErrors: "exclamationmark.triangle"
            case .errorLogEntries: "list.bullet.rectangle"
            case .availableSpare: "shippingbox"
            }
        }

        /// Whether a non-zero reading of this kind indicates a problem.
        ///
        /// Error log entries are deliberately excluded: healthy drives routinely
        /// log recoverable events, and
        /// ``DriveHealthStatus/evaluate(lifetime:criticalWarning:mediaErrors:)``
        /// does not consider them either. Highlighting them would contradict the
        /// status shown beside them.
        public var isFaultCounter: Bool {
            switch self {
            case .mediaErrors: true
            default: false
            }
        }
    }

    public let kind: Kind
    public let value: DriveMetricValue

    public var id: Kind { kind }

    /// Creates a reading.
    ///
    /// - Parameters:
    ///   - kind: What was measured.
    ///   - value: The measurement, carrying its own unit.
    public init(kind: Kind, value: DriveMetricValue) {
        self.kind = kind
        self.value = value
    }

    /// Label suitable for display in the interface.
    public var title: String { kind.title }

    /// The reading rendered for display, such as `35 °C` or `116 TB`.
    public var formattedValue: String { value.formatted }

    /// Whether this reading should be highlighted as a problem.
    public var indicatesFault: Bool {
        guard kind.isFaultCounter else { return false }
        if case .count(let count) = value { return count > 0 }
        return false
    }
}

/// A drive reading together with the unit it is measured in.
public enum DriveMetricValue: Sendable, Hashable {
    case count(UInt64)
    case bytes(UInt64)
    case hours(UInt64)
    case celsius(Double)
    case percentage(Int)

    /// The value rendered for display, including its unit.
    public var formatted: String {
        switch self {
        case .count(let count):
            count.formatted(.number)
        case .bytes(let bytes):
            Int64(clamping: bytes).formatted(.byteCount(style: .file))
        case .hours(let hours):
            String(
                localized: "\(hours.formatted(.number)) h",
                bundle: .module,
                comment: "A duration in hours, such as 3,781 h"
            )
        case .celsius(let degrees):
            Measurement(value: degrees, unit: UnitTemperature.celsius)
                .formatted(
                    .measurement(
                        width: .abbreviated,
                        usage: .asProvided,
                        numberFormatStyle: .number.precision(.fractionLength(0))
                    )
                )
        case .percentage(let percent):
            percent.formatted(.percent)
        }
    }
}
