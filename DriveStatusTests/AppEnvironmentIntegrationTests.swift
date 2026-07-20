//
//  AppEnvironmentIntegrationTests.swift
//  DriveStatusTests
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Testing
@testable import DriveStatus

/// Exercises the composition root against the real service and the real drives
/// in this Mac.
///
/// The other app tests use a stub, so this is the only place that proves the
/// whole chain — service, view model, router — is actually wired together.
/// Serialized because each test builds its own service and scans real hardware.
/// Two services mean two coalescing slots, so nothing stops them opening the
/// exclusive NVMe user client at once — and `@MainActor` does not serialise them
/// either, since the main actor is reentrant across the `await`.
@MainActor
@Suite("App environment integration", .serialized)
struct AppEnvironmentIntegrationTests {

    @Test("A refresh carries real drives through to the router's selection")
    func refreshWiresRealServiceThroughToRouter() async {
        // An explicit source, so a previously persisted debug choice cannot
        // quietly turn this into a test of the simulated fixtures.
        let environment = AppEnvironment(service: DriveHealthService(source: .automatic))

        await environment.refresh()

        #expect(environment.driveList.failure == nil)
        #expect(environment.driveList.drives.isEmpty == false)
        #expect(environment.driveList.phase == .loaded)
        #expect(environment.router.selectedDriveID != nil)
        #expect(environment.driveList.drives.allSatisfy { $0.identity.modelName.isEmpty == false })
    }

    @Test("The selected drive is resolvable, which is what the detail pane needs")
    func selectedDriveResolvesForDetailPane() async {
        let environment = AppEnvironment(service: DriveHealthService(source: .automatic))
        await environment.refresh()

        let selected = environment.driveList.drive(withID: environment.router.selectedDriveID)
        #expect(selected != nil)

        // Whatever the source, an internal SSD must report a displayable
        // lifetime somewhere in the list, otherwise the app's headline feature
        // has nothing to show.
        let reportsLifetime = environment.driveList.drives.contains { $0.reportsLifetime }
        #expect(reportsLifetime)
    }
}
