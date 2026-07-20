//
//  DriveHealthServiceTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

@Suite("Drive health service")
struct DriveHealthServiceTests {

    @Test("The simulated source returns its fixtures")
    func simulatedSourceReturnsFixtures() async throws {
        let service = DriveHealthService(source: .simulated)
        let drives = try await service.scanDrives()

        #expect(drives.count == SimulatedDataSource.fixtures.count)
        #expect(drives.allSatisfy { $0.providedBy == .simulated })
    }

    @Test("Drives needing attention sort to the top")
    func sortsWorstDriveFirst() async throws {
        let service = DriveHealthService(source: .simulated)
        let drives = try await service.scanDrives()

        let severities = drives.map(\.status.severity)
        #expect(severities == severities.sorted(by: >))
        #expect(drives.first?.status == .critical)
        #expect(drives.last?.status == .healthy)
    }

    @Test("Every simulated drive reports a lifetime inside the displayable range")
    func simulatedLifetimesAreInRange() async throws {
        let service = DriveHealthService(source: .simulated)
        let drives = try await service.scanDrives()

        for drive in drives {
            let lifetime = try #require(drive.lifetime)
            #expect((0...100).contains(lifetime.remainingPercentage))
        }
    }

    @Test("Selecting a source changes which one subsequent scans use")
    func selectingSourceChangesProvider() async throws {
        let service = DriveHealthService(source: .simulated)
        #expect(await service.selectedSource == .simulated)

        await service.selectSource(.ioRegistry)
        #expect(await service.selectedSource == .ioRegistry)
    }

    @Test("Available sources always offer automatic and simulated")
    func availableSourcesIncludeAutomaticAndSimulated() async {
        let service = DriveHealthService()
        let available = await service.availableSources()

        #expect(available.contains(.automatic))
        #expect(available.contains(.simulated))
    }

    @Test("The IORegistry source reports drives but no lifetime")
    func ioRegistrySourceReportsNoLifetime() async throws {
        let service = DriveHealthService(source: .ioRegistry)
        let drives = try await service.scanDrives()

        #expect(!drives.isEmpty)
        #expect(drives.allSatisfy { $0.lifetime == nil })
        #expect(drives.allSatisfy { $0.status == .unknown })
        #expect(drives.allSatisfy { $0.identity.bsdName != nil })
    }
}
