//
//  SimulatedDataSource.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// Fixed sample drives covering each health level.
///
/// Exists so the interface can be built and tested without depending on the
/// hardware in the machine running the code.
struct SimulatedDataSource: DriveDataSource {

    var kind: DriveDataSourceKind { .simulated }

    func isAvailable() async -> Bool { true }

    func loadDrives() async throws -> [DriveHealth] {
        Self.fixtures
    }
}

extension SimulatedDataSource {

    static let fixtures: [DriveHealth] = [
        makeFixture(
            model: "APPLE SSD AP1024Q",
            serial: "SIM0000000000001",
            bsdName: "disk0",
            capacityBytes: 1_000_555_581_440,
            connection: .nvme,
            isInternal: true,
            percentageUsed: 4,
            availableSpare: 100,
            spareThreshold: 99,
            celsius: 38,
            powerOnHours: 3_781,
            powerCycles: 312,
            bytesWritten: 116_398_800_000_000,
            bytesRead: 381_912_000_000_000,
            unsafeShutdowns: 22,
            mediaErrors: 0
        ),
        makeFixture(
            model: "Samsung SSD 970 EVO Plus 2TB",
            serial: "SIM0000000000002",
            bsdName: "disk4",
            capacityBytes: 2_000_398_934_016,
            connection: .thunderbolt,
            isInternal: false,
            percentageUsed: 82,
            availableSpare: 96,
            spareThreshold: 10,
            celsius: 51,
            powerOnHours: 29_450,
            powerCycles: 1_884,
            bytesWritten: 1_182_000_000_000_000,
            bytesRead: 903_000_000_000_000,
            unsafeShutdowns: 141,
            mediaErrors: 3
        ),
        makeFixture(
            model: "Crucial MX500 500GB",
            serial: "SIM0000000000003",
            bsdName: "disk6",
            capacityBytes: 500_107_862_016,
            connection: .usb,
            isInternal: false,
            percentageUsed: 98,
            availableSpare: 4,
            spareThreshold: 10,
            celsius: 44,
            powerOnHours: 51_002,
            powerCycles: 4_205,
            bytesWritten: 2_410_000_000_000_000,
            bytesRead: 1_733_000_000_000_000,
            unsafeShutdowns: 388,
            mediaErrors: 127
        )
    ]

    private static func makeFixture(
        model: String,
        serial: String,
        bsdName: String,
        capacityBytes: Int64,
        connection: DriveConnection,
        isInternal: Bool,
        percentageUsed: Int,
        availableSpare: Int,
        spareThreshold: Int,
        celsius: Double,
        powerOnHours: UInt64,
        powerCycles: UInt64,
        bytesWritten: UInt64,
        bytesRead: UInt64,
        unsafeShutdowns: UInt64,
        mediaErrors: UInt64
    ) -> DriveHealth {
        let lifetime = DriveLifetime(
            percentageUsed: percentageUsed,
            availableSparePercentage: availableSpare,
            availableSpareThresholdPercentage: spareThreshold
        )

        return DriveHealth(
            identity: DriveIdentity(
                modelName: model,
                serialNumber: serial,
                firmwareRevision: "1.0",
                bsdName: bsdName,
                capacityBytes: capacityBytes,
                connection: connection,
                medium: .solidState,
                isInternal: isInternal
            ),
            lifetime: lifetime,
            status: DriveHealthStatus.evaluate(lifetime: lifetime, mediaErrors: mediaErrors),
            metrics: [
                DriveMetric(kind: .temperature, value: .celsius(celsius)),
                DriveMetric(kind: .powerOnHours, value: .hours(powerOnHours)),
                DriveMetric(kind: .powerCycles, value: .count(powerCycles)),
                DriveMetric(kind: .dataWritten, value: .bytes(bytesWritten)),
                DriveMetric(kind: .dataRead, value: .bytes(bytesRead)),
                DriveMetric(kind: .unsafeShutdowns, value: .count(unsafeShutdowns)),
                DriveMetric(kind: .availableSpare, value: .percentage(availableSpare)),
                DriveMetric(kind: .mediaErrors, value: .count(mediaErrors)),
                DriveMetric(kind: .errorLogEntries, value: .count(mediaErrors))
            ],
            providedBy: .simulated
        )
    }
}
