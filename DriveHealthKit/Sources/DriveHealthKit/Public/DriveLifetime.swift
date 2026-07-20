//
//  DriveLifetime.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// How much of a solid-state drive's rated write endurance is left.
///
/// ``remainingPercentage`` is the headline value the app displays. It starts at
/// `100` on an unused drive and falls to `0` once the manufacturer's rated
/// endurance has been consumed. Reaching `0` is not a failure — drives commonly
/// keep working past their rating — but it does mean the drive is out of warranty
/// terms and should no longer hold the only copy of anything.
public struct DriveLifetime: Sendable, Hashable {
    public let remainingPercentage: Int

    /// Portion of the controller's spare block pool still available, or `nil`
    /// when the drive does not report one.
    public let availableSparePercentage: Int?

    /// The spare level below which the manufacturer considers the drive to be
    /// failing, or `nil` when the drive does not report one.
    public let availableSpareThresholdPercentage: Int?

    /// Creates a lifetime value from an already-inverted remaining figure.
    ///
    /// - Parameters:
    ///   - remainingPercentage: Endurance left, clamped into `0...100`.
    ///   - availableSparePercentage: Spare blocks left, or `nil` when unreported.
    ///   - availableSpareThresholdPercentage: Manufacturer spare threshold, or `nil` when unreported.
    public init(
        remainingPercentage: Int,
        availableSparePercentage: Int? = nil,
        availableSpareThresholdPercentage: Int? = nil
    ) {
        self.remainingPercentage = min(max(remainingPercentage, 0), 100)
        self.availableSparePercentage = availableSparePercentage
        self.availableSpareThresholdPercentage = availableSpareThresholdPercentage
    }

    /// Creates a lifetime value from an NVMe-style *percentage used* reading.
    ///
    /// NVMe drives report consumption rather than remaining life, and a worn
    /// drive may legitimately report more than `100`. Both directions are
    /// clamped so that ``remainingPercentage`` always lands in `0...100`.
    ///
    /// - Parameters:
    ///   - percentageUsed: Portion of rated endurance consumed, as reported by the drive.
    ///   - availableSparePercentage: Spare blocks left, or `nil` when unreported.
    ///   - availableSpareThresholdPercentage: Manufacturer spare threshold, or `nil` when unreported.
    public init(
        percentageUsed: Int,
        availableSparePercentage: Int? = nil,
        availableSpareThresholdPercentage: Int? = nil
    ) {
        // Clamped before the subtraction, not after: a garbage reading of
        // `Int.min` would trap on `100 - percentageUsed`.
        let used = min(max(percentageUsed, 0), 100)
        self.init(
            remainingPercentage: 100 - used,
            availableSparePercentage: availableSparePercentage,
            availableSpareThresholdPercentage: availableSpareThresholdPercentage
        )
    }

    /// Endurance left expressed as a `0...1` fraction, for progress indicators.
    public var remainingFraction: Double {
        Double(remainingPercentage) / 100
    }

    /// Whether the spare block pool has fallen to or below the manufacturer's
    /// threshold, which is a hardware failure indicator rather than normal wear.
    ///
    /// Returns `false` when either value is unreported.
    public var isSpareDepleted: Bool {
        guard let availableSparePercentage, let availableSpareThresholdPercentage else { return false }
        return availableSparePercentage <= availableSpareThresholdPercentage
    }
}
