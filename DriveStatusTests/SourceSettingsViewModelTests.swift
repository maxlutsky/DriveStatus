//
//  SourceSettingsViewModelTests.swift
//  DriveStatusTests
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Foundation
import Testing
@testable import DriveStatus

@MainActor
@Suite("Source settings view model")
struct SourceSettingsViewModelTests {

    private func makeDefaults() -> UserDefaults {
        let suiteName = "DriveStatusTests.\(UUID().uuidString)"
        return UserDefaults(suiteName: suiteName) ?? .standard
    }

    @Test("Choosing a source applies it to the service and remembers it")
    func selectionPersistsAndApplies() async {
        let defaults = makeDefaults()
        let service = StubDriveHealthService()
        let viewModel = SourceSettingsViewModel(service: service, defaults: defaults)

        await viewModel.select(.ioRegistry)

        #expect(viewModel.selectedSource == .ioRegistry)
        #expect(await service.selectedSource == .ioRegistry)
        #expect(defaults.string(forKey: "selectedDriveDataSource") == "ioRegistry")
    }

    @Test("A remembered source is restored on the next launch")
    func restoresPersistedSelection() async {
        let defaults = makeDefaults()
        defaults.set(DriveDataSourceKind.ioRegistry.rawValue, forKey: "selectedDriveDataSource")

        let service = StubDriveHealthService()
        let viewModel = SourceSettingsViewModel(service: service, defaults: defaults)
        await viewModel.load()

        #expect(viewModel.selectedSource == .ioRegistry)
        #expect(await service.selectedSource == .ioRegistry)
    }

    @Test("A remembered source that this Mac cannot run is not restored")
    func ignoresPersistedSourceThatIsUnavailable() async {
        let defaults = makeDefaults()
        defaults.set(DriveDataSourceKind.smartctl.rawValue, forKey: "selectedDriveDataSource")

        // smartctl is deliberately absent from the available list.
        let service = StubDriveHealthService(
            selectedSource: .automatic,
            available: [.automatic, .simulated]
        )
        let viewModel = SourceSettingsViewModel(service: service, defaults: defaults)
        await viewModel.load()

        #expect(viewModel.selectedSource != .smartctl)
        #expect(viewModel.isAvailable(.smartctl) == false)
    }

    @Test("Every source is offered so unavailable ones can be shown disabled")
    func offersEverySourceIncludingUnavailable() async {
        let service = StubDriveHealthService(available: [.automatic, .simulated])
        let viewModel = SourceSettingsViewModel(service: service, defaults: makeDefaults())
        await viewModel.load()

        #expect(viewModel.allSources.contains(.smartctl))
        #expect(viewModel.allSources.contains(.nvmeSMART))
        #expect(viewModel.isAvailable(.simulated))
    }
}
