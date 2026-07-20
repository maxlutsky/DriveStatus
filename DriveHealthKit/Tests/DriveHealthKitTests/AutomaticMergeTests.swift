//
//  AutomaticMergeTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

/// A source that returns a fixed set of drives.
private struct StaticDataSource: DriveDataSource {
    let kind: DriveDataSourceKind
    var drives: [DriveHealth] = []
    var available = true
    var failure: (any Error)?

    func isAvailable() async -> Bool { available }

    func loadDrives() async throws -> [DriveHealth] {
        if let failure { throw failure }
        return drives
    }
}

private func makeDrive(
    model: String,
    serial: String?,
    bsdName: String? = nil,
    percentageUsed: Int? = nil,
    medium: DriveMedium = .unknown,
    connection: DriveConnection = .unknown,
    metrics: [DriveMetric] = [],
    providedBy: DriveDataSourceKind
) -> DriveHealth {
    let lifetime = percentageUsed.map { DriveLifetime(percentageUsed: $0) }
    return DriveHealth(
        identity: DriveIdentity(
            modelName: model,
            serialNumber: serial,
            bsdName: bsdName,
            connection: connection,
            medium: medium,
            isInternal: true
        ),
        lifetime: lifetime,
        status: DriveHealthStatus.evaluate(lifetime: lifetime),
        metrics: metrics,
        providedBy: providedBy
    )
}

/// Covers automatic mode combining every source rather than stopping at the
/// first that returns anything.
///
/// The behaviour this replaces hid every external drive on a Mac with an
/// internal NVMe SSD: the NVMe source matched only the internal drive, returned
/// a non-empty result, and the scan stopped before reaching the source that
/// could see the rest.
@Suite("Automatic merge")
struct AutomaticMergeTests {

    private func service(_ sources: [any DriveDataSource]) -> DriveHealthService {
        DriveHealthService(source: .automatic, sources: sources)
    }

    @Test("Drives only one source can see are still reported")
    func mergesDrivesAcrossSources() async throws {
        let internalDrive = makeDrive(
            model: "APPLE SSD", serial: "INTERNAL", percentageUsed: 5, providedBy: .nvmeSMART
        )
        let external = makeDrive(
            model: "External SSD", serial: "EXTERNAL", bsdName: "disk14",
            connection: .usb, providedBy: .ioRegistry
        )

        let drives = try await service([
            StaticDataSource(kind: .nvmeSMART, drives: [internalDrive]),
            StaticDataSource(kind: .ioRegistry, drives: [internalDrive, external])
        ]).scanDrives()

        #expect(drives.count == 2)
        #expect(drives.contains { $0.identity.serialNumber == "EXTERNAL" })
    }

    @Test("A drive seen by several sources is reported once")
    func doesNotDuplicateTheSameDrive() async throws {
        let fromNVMe = makeDrive(model: "APPLE SSD", serial: "SAME", percentageUsed: 5, providedBy: .nvmeSMART)
        let fromRegistry = makeDrive(model: "APPLE SSD", serial: "SAME", bsdName: "disk0", providedBy: .ioRegistry)

        let drives = try await service([
            StaticDataSource(kind: .nvmeSMART, drives: [fromNVMe]),
            StaticDataSource(kind: .ioRegistry, drives: [fromRegistry])
        ]).scanDrives()

        #expect(drives.count == 1)
    }

    @Test("The reading that knows the lifetime wins, and keeps what the other knew")
    func keepsRichestReadingAndFillsGaps() async throws {
        // The NVMe source reports endurance but no BSD name; IORegistry is the
        // other way round. Neither alone is the full picture.
        let fromNVMe = makeDrive(
            model: "APPLE SSD", serial: "SAME", percentageUsed: 5,
            medium: .solidState, providedBy: .nvmeSMART
        )
        let fromRegistry = makeDrive(
            model: "APPLE SSD", serial: "SAME", bsdName: "disk0",
            connection: .nvme, providedBy: .ioRegistry
        )

        let drives = try await service([
            StaticDataSource(kind: .nvmeSMART, drives: [fromNVMe]),
            StaticDataSource(kind: .ioRegistry, drives: [fromRegistry])
        ]).scanDrives()

        let drive = try #require(drives.first)
        #expect(drive.lifetime?.remainingPercentage == 95)
        #expect(drive.identity.bsdName == "disk0")
        #expect(drive.identity.connection == .nvme)
        #expect(drive.identity.medium == .solidState)
    }

    @Test("Drives without a serial are matched on their BSD name")
    func matchesOnBSDNameWhenSerialIsMissing() async throws {
        let first = makeDrive(model: "Enclosure", serial: nil, bsdName: "disk9", providedBy: .smartctl)
        let second = makeDrive(
            model: "Enclosure", serial: nil, bsdName: "disk9",
            percentageUsed: 20, providedBy: .ioRegistry
        )

        let drives = try await service([
            StaticDataSource(kind: .smartctl, drives: [first]),
            StaticDataSource(kind: .ioRegistry, drives: [second])
        ]).scanDrives()

        #expect(drives.count == 1)
        #expect(drives.first?.lifetime?.remainingPercentage == 80)
    }

    @Test("One source failing does not discard what the others found")
    func survivesAFailingSource() async throws {
        let external = makeDrive(model: "External", serial: "EXTERNAL", providedBy: .ioRegistry)

        let drives = try await service([
            StaticDataSource(kind: .nvmeSMART, failure: DriveHealthError.accessDenied),
            StaticDataSource(kind: .ioRegistry, drives: [external])
        ]).scanDrives()

        #expect(drives.count == 1)
        #expect(drives.first?.identity.serialNumber == "EXTERNAL")
    }

    @Test("When every source fails the failure is reported")
    func reportsFailureWhenNothingSucceeds() async {
        let failing = service([
            StaticDataSource(kind: .nvmeSMART, failure: DriveHealthError.accessDenied),
            StaticDataSource(kind: .ioRegistry, failure: DriveHealthError.accessDenied)
        ])

        await #expect(throws: DriveHealthError.self) {
            try await failing.scanDrives()
        }
    }
}
