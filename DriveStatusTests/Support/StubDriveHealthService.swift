//
//  StubDriveHealthService.swift
//  DriveStatusTests
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Foundation

/// Stands in for the real service so view models can be tested without hardware.
///
/// That this compiles at all is part of the point: the app-side test target can
/// build a complete `DriveHealth` from the package's public API alone, without
/// reaching any data source.
actor StubDriveHealthService: DriveHealthProviding {

    private(set) var selectedSource: DriveDataSourceKind
    private(set) var scanCount = 0

    private var result: Result<[DriveHealth], any Error>
    private let available: [DriveDataSourceKind]

    init(
        result: Result<[DriveHealth], any Error> = .success([]),
        selectedSource: DriveDataSourceKind = .simulated,
        available: [DriveDataSourceKind] = [.automatic, .simulated, .ioRegistry]
    ) {
        self.result = result
        self.selectedSource = selectedSource
        self.available = available
    }

    func setResult(_ result: Result<[DriveHealth], any Error>) {
        self.result = result
    }

    func scanDrives() async throws -> [DriveHealth] {
        scanCount += 1
        return try result.get()
    }

    func availableSources() async -> [DriveDataSourceKind] {
        available
    }

    func selectSource(_ kind: DriveDataSourceKind) async {
        selectedSource = kind
    }
}

enum DriveFixture {

    /// Builds a drive using only the package's public API.
    static func make(
        model: String = "Test SSD",
        serial: String = "TEST-0001",
        percentageUsed: Int = 10,
        status: DriveHealthStatus? = nil,
        metrics: [DriveMetric] = []
    ) -> DriveHealth {
        let lifetime = DriveLifetime(percentageUsed: percentageUsed)
        return DriveHealth(
            identity: DriveIdentity(
                modelName: model,
                serialNumber: serial,
                bsdName: "disk9",
                capacityBytes: 500_107_862_016,
                connection: .nvme,
                isInternal: true
            ),
            lifetime: lifetime,
            status: status ?? DriveHealthStatus.evaluate(lifetime: lifetime),
            metrics: metrics,
            providedBy: .simulated
        )
    }
}
