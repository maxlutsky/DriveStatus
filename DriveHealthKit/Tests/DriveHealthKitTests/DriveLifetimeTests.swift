//
//  DriveLifetimeTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

@Suite("Drive lifetime")
struct DriveLifetimeTests {

    @Test("Percentage used inverts into percentage remaining")
    func invertsPercentageUsed() {
        #expect(DriveLifetime(percentageUsed: 0).remainingPercentage == 100)
        #expect(DriveLifetime(percentageUsed: 5).remainingPercentage == 95)
        #expect(DriveLifetime(percentageUsed: 80).remainingPercentage == 20)
        #expect(DriveLifetime(percentageUsed: 100).remainingPercentage == 0)
    }

    @Test("A drive worn past its rating clamps to zero rather than going negative")
    func clampsWornDriveToZero() {
        #expect(DriveLifetime(percentageUsed: 101).remainingPercentage == 0)
        #expect(DriveLifetime(percentageUsed: 255).remainingPercentage == 0)
    }

    @Test("A nonsensical negative reading clamps to full rather than exceeding 100")
    func clampsNegativeReadingToFull() {
        #expect(DriveLifetime(percentageUsed: -20).remainingPercentage == 100)
        #expect(DriveLifetime(remainingPercentage: 140).remainingPercentage == 100)
    }

    @Test("Remaining fraction tracks the percentage for progress indicators")
    func remainingFractionMatchesPercentage() {
        #expect(DriveLifetime(percentageUsed: 0).remainingFraction == 1.0)
        #expect(DriveLifetime(percentageUsed: 50).remainingFraction == 0.5)
        #expect(DriveLifetime(percentageUsed: 100).remainingFraction == 0.0)
    }

    @Test("Spare is depleted only once it reaches the manufacturer threshold")
    func detectsDepletedSpare() {
        let healthy = DriveLifetime(
            percentageUsed: 5,
            availableSparePercentage: 100,
            availableSpareThresholdPercentage: 99
        )
        let atThreshold = DriveLifetime(
            percentageUsed: 5,
            availableSparePercentage: 10,
            availableSpareThresholdPercentage: 10
        )
        let below = DriveLifetime(
            percentageUsed: 5,
            availableSparePercentage: 4,
            availableSpareThresholdPercentage: 10
        )

        #expect(healthy.isSpareDepleted == false)
        #expect(atThreshold.isSpareDepleted)
        #expect(below.isSpareDepleted)
    }

    @Test("A drive that reports no spare figures is not treated as depleted")
    func unreportedSpareIsNotDepletion() {
        #expect(DriveLifetime(percentageUsed: 5).isSpareDepleted == false)
        #expect(
            DriveLifetime(percentageUsed: 5, availableSparePercentage: 4).isSpareDepleted == false
        )
    }
}
