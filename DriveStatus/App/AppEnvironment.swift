//
//  AppEnvironment.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Observation

/// The app's composition root.
///
/// Builds the service and the view models once, and is the only place that
/// knows how they fit together. Views reach it through the SwiftUI environment
/// and never construct dependencies themselves.
@MainActor
@Observable
final class AppEnvironment {

    let router: AppRouter
    let driveList: DriveListViewModel
    let sourceSettings: SourceSettingsViewModel

    /// Creates the environment.
    ///
    /// - Parameter service: Supplies drive readings. Defaults to the real
    ///   service; previews and tests pass a stub.
    init(service: any DriveHealthProviding = DriveHealthService()) {
        self.router = AppRouter()
        self.driveList = DriveListViewModel(service: service)
        self.sourceSettings = SourceSettingsViewModel(service: service)
    }

    /// Restores the persisted source, then performs the first scan.
    func start() async {
        await sourceSettings.load()
        await refresh()
    }

    /// Rescans and keeps the detail pane pointed at a drive that still exists.
    func refresh() async {
        await driveList.scan()
        router.reconcileSelection(with: driveList.drives)
    }

    /// Switches data source and immediately rescans, so the change is visible
    /// without a separate refresh.
    ///
    /// - Parameter kind: The source to use from now on.
    func selectSource(_ kind: DriveDataSourceKind) async {
        await sourceSettings.select(kind)
        await refresh()
    }
}
