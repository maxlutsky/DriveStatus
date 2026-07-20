//
//  DriveListViewModelTests.swift
//  DriveStatusTests
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Testing
@testable import DriveStatus

@MainActor
@Suite("Drive list view model")
struct DriveListViewModelTests {

    @Test("A successful scan publishes the drives and lands in the loaded phase")
    func successfulScanPublishesDrives() async {
        let service = StubDriveHealthService(result: .success([DriveFixture.make()]))
        let viewModel = DriveListViewModel(service: service)

        await viewModel.scan()

        #expect(viewModel.drives.count == 1)
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.failure == nil)
    }

    @Test("A failed scan surfaces the message and its recovery suggestion")
    func failedScanSurfacesMessage() async {
        let service = StubDriveHealthService(result: .failure(DriveHealthError.accessDenied))
        let viewModel = DriveListViewModel(service: service)

        await viewModel.scan()

        let failure = viewModel.failure
        #expect(failure != nil)
        #expect(failure?.message.isEmpty == false)
        #expect(failure?.recovery?.isEmpty == false)
    }

    @Test("A failed rescan keeps the drives already on screen")
    func failedRescanKeepsExistingDrives() async {
        let service = StubDriveHealthService(result: .success([DriveFixture.make()]))
        let viewModel = DriveListViewModel(service: service)
        await viewModel.scan()

        await service.setResult(.failure(DriveHealthError.readFailed(reason: "device busy")))
        await viewModel.scan()

        // A transient failure must not blank a working list.
        #expect(viewModel.drives.count == 1)
        #expect(viewModel.failure != nil)
    }

    @Test("The empty state waits for a scan to finish before appearing")
    func emptyStateOnlyAfterScanCompletes() async {
        let service = StubDriveHealthService(result: .success([]))
        let viewModel = DriveListViewModel(service: service)

        #expect(viewModel.isEmpty == false)

        await viewModel.scan()

        #expect(viewModel.isEmpty)
    }

    @Test("Looking a drive up by identifier finds it, and tolerates a stale one")
    func looksUpDriveByIdentifier() async {
        let drive = DriveFixture.make(serial: "ABC-123")
        let service = StubDriveHealthService(result: .success([drive]))
        let viewModel = DriveListViewModel(service: service)
        await viewModel.scan()

        #expect(viewModel.drive(withID: "ABC-123")?.identity.serialNumber == "ABC-123")
        #expect(viewModel.drive(withID: "does-not-exist") == nil)
        #expect(viewModel.drive(withID: nil) == nil)
    }
}
