//
//  SourceSettingsViewModel.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Foundation
import Observation

/// Backs the debug data-source picker.
///
/// Temporary. Once one source proves sufficient this screen and its view model
/// should be deleted, leaving `DriveHealthService` to pick for itself.
@MainActor
@Observable
final class SourceSettingsViewModel {

    private(set) var selectedSource: DriveDataSourceKind = .automatic
    private(set) var availableSources: [DriveDataSourceKind] = [.automatic]

    private let service: any DriveHealthProviding
    private let defaults: UserDefaults

    private static let storageKey = "selectedDriveDataSource"

    /// Creates the view model.
    ///
    /// - Parameters:
    ///   - service: The service whose source is being switched.
    ///   - defaults: Where the choice is persisted across launches.
    init(service: any DriveHealthProviding, defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults
    }

    /// Every source, so unavailable ones can be shown disabled rather than
    /// hidden — knowing a source exists but cannot run here is the point of
    /// this screen.
    var allSources: [DriveDataSourceKind] {
        [.automatic] + DriveDataSourceKind.concreteSources
    }

    /// Restores the persisted choice and works out what this Mac supports.
    ///
    /// A persisted source that is no longer available falls back to
    /// ``DriveDataSourceKind/automatic`` rather than failing every scan.
    func load() async {
        availableSources = await service.availableSources()

        let stored = defaults.string(forKey: Self.storageKey)
            .flatMap(DriveDataSourceKind.init(rawValue:))

        if let stored, availableSources.contains(stored) {
            selectedSource = stored
            await service.selectSource(stored)
        } else {
            selectedSource = await service.selectedSource
        }
    }

    /// Switches the active source and remembers the choice.
    ///
    /// - Parameter kind: The source to use for subsequent scans.
    func select(_ kind: DriveDataSourceKind) async {
        selectedSource = kind
        defaults.set(kind.rawValue, forKey: Self.storageKey)
        await service.selectSource(kind)
    }

    /// Whether a source can run on this Mac.
    ///
    /// - Parameter kind: The source to check.
    /// - Returns: `true` when it is usable.
    func isAvailable(_ kind: DriveDataSourceKind) -> Bool {
        availableSources.contains(kind)
    }
}
