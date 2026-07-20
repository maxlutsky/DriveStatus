//
//  LiveHardwareTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

/// Exercises the real sources against whatever hardware is running the tests.
///
/// Each test skips itself when its source is unavailable, so the suite stays
/// green on a machine without NVMe or without smartmontools.
///
/// Serialized because the NVMe SMART user client is exclusive: two tests opening
/// it at once would make one of them fail for reasons that have nothing to do
/// with what it is testing.
@Suite("Live hardware", .serialized)
struct LiveHardwareTests {

    @Test("Overlapping scans are coalesced instead of fighting over the device")
    func overlappingScansAreCoalesced() async throws {
        let service = DriveHealthService()

        let results = try await withThrowingTaskGroup(of: [DriveHealth].self) { group in
            for _ in 0..<8 {
                group.addTask { try await service.scanDrives() }
            }
            var collected: [[DriveHealth]] = []
            for try await result in group {
                collected.append(result)
            }
            return collected
        }

        #expect(results.count == 8)
        #expect(results.allSatisfy { !$0.isEmpty })

        // Every caller must observe the same scan, not a partially failed one.
        let identitySets = results.map { Set($0.map(\.id)) }
        #expect(Set(identitySets).count == 1)
    }

    @Test("The NVMe source reads a plausible SMART log")
    func nvmeSourceReadsPlausibleValues() async throws {
        let source = NVMeSMARTDataSource()

        // Skipped only when the machine genuinely has no NVMe SMART drive.
        // Previously this ran inside `withKnownIssue(isIntermittent: true)`,
        // which also swallowed real failures on machines that do have one —
        // meaning the only test of the preferred production source could never
        // fail.
        guard await source.isAvailable() else { return }

        let drives = try await source.loadDrives()
        #expect(!drives.isEmpty)

        for drive in drives {
            let lifetime = try #require(drive.lifetime)
            #expect((0...100).contains(lifetime.remainingPercentage))
            #expect(drive.identity.modelName.isEmpty == false)
            #expect(drive.identity.id.isEmpty == false)

            // A drive reporting a temperature outside this range means the
            // Kelvin conversion is wrong, not that the hardware is on fire.
            if case .celsius(let degrees)? = drive.metric(.temperature)?.value {
                #expect((-40...120).contains(degrees))
            }
        }
    }

    @Test("The NVMe and smartctl sources agree on remaining lifetime")
    func sourcesAgreeOnLifetime() async throws {
        let nvme = NVMeSMARTDataSource()
        let smartctl = SMARTCTLDataSource()

        guard await nvme.isAvailable(), await smartctl.isAvailable() else { return }

        let nvmeDrives = try await nvme.loadDrives()
        let smartctlDrives = try await smartctl.loadDrives()

        var comparisons = 0
        for nvmeDrive in nvmeDrives {
            guard let match = smartctlDrives.first(
                where: { $0.identity.serialNumber == nvmeDrive.identity.serialNumber }
            ) else { continue }

            comparisons += 1
            #expect(nvmeDrive.lifetime?.remainingPercentage == match.lifetime?.remainingPercentage)
            #expect(nvmeDrive.identity.modelName == match.identity.modelName)
        }

        // Without this the test passes while asserting nothing, which is what
        // happens if the two sources ever stop agreeing on serial numbers.
        #expect(comparisons > 0, "Both sources reported drives but none matched by serial number.")
    }

    @Test("Automatic selection produces at least one drive on real hardware")
    func automaticSelectionFindsADrive() async throws {
        let service = DriveHealthService()
        let drives = try await service.scanDrives()

        #expect(!drives.isEmpty)
        #expect(drives.allSatisfy { $0.identity.modelName.isEmpty == false })
    }
}
