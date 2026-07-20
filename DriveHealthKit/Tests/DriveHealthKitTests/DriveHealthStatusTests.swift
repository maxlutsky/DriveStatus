//
//  DriveHealthStatusTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

@Suite("Drive health status")
struct DriveHealthStatusTests {

    @Test("Endurance maps onto the status bands", arguments: [
        (100, DriveHealthStatus.healthy),
        (50, DriveHealthStatus.healthy),
        (21, DriveHealthStatus.healthy),
        (20, DriveHealthStatus.warning),
        (6, DriveHealthStatus.warning),
        (5, DriveHealthStatus.critical),
        (0, DriveHealthStatus.critical)
    ])
    func mapsEnduranceToBands(remaining: Int, expected: DriveHealthStatus) {
        let lifetime = DriveLifetime(remainingPercentage: remaining)
        #expect(DriveHealthStatus.evaluate(lifetime: lifetime) == expected)
    }

    @Test("A controller critical warning outranks healthy endurance")
    func criticalWarningOutranksEndurance() {
        let lifetime = DriveLifetime(percentageUsed: 0)
        #expect(DriveHealthStatus.evaluate(lifetime: lifetime, criticalWarning: 0x01) == .critical)
    }

    @Test("A depleted spare pool outranks healthy endurance")
    func depletedSpareOutranksEndurance() {
        let lifetime = DriveLifetime(
            percentageUsed: 2,
            availableSparePercentage: 5,
            availableSpareThresholdPercentage: 10
        )
        #expect(DriveHealthStatus.evaluate(lifetime: lifetime) == .critical)
    }

    @Test("A drive reporting no endurance is unknown rather than healthy")
    func noEnduranceIsUnknown() {
        #expect(DriveHealthStatus.evaluate(lifetime: nil) == .unknown)
    }

    @Test("Media errors downgrade an otherwise healthy drive")
    func mediaErrorsDowngradeHealthy() {
        let lifetime = DriveLifetime(percentageUsed: 1)
        #expect(DriveHealthStatus.evaluate(lifetime: lifetime, mediaErrors: 1) == .warning)
        #expect(DriveHealthStatus.evaluate(lifetime: nil, mediaErrors: 1) == .warning)
    }

    @Test("Severity orders worst first and ranks unknown below healthy")
    func severityOrdering() {
        #expect(DriveHealthStatus.critical.severity > DriveHealthStatus.warning.severity)
        #expect(DriveHealthStatus.warning.severity > DriveHealthStatus.healthy.severity)
        #expect(DriveHealthStatus.healthy.severity > DriveHealthStatus.unknown.severity)
    }
}
