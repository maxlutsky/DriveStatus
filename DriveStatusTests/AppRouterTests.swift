//
//  AppRouterTests.swift
//  DriveStatusTests
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Testing
@testable import DriveStatus

@MainActor
@Suite("App router")
struct AppRouterTests {

    @Test("An empty scan clears the selection")
    func emptyScanClearsSelection() {
        let router = AppRouter()
        router.select(driveID: "TEST-0001")

        router.reconcileSelection(with: [])

        #expect(router.selectedDriveID == nil)
    }

    @Test("A selection that still exists is left alone")
    func survivingSelectionIsKept() {
        let router = AppRouter()
        let drives = [DriveFixture.make(serial: "A"), DriveFixture.make(serial: "B")]
        router.select(driveID: "B")

        router.reconcileSelection(with: drives)

        #expect(router.selectedDriveID == "B")
    }

    @Test("A selection that disappeared falls back to the first drive")
    func staleSelectionFallsBackToFirstDrive() {
        let router = AppRouter()
        let drives = [DriveFixture.make(serial: "A"), DriveFixture.make(serial: "B")]
        router.select(driveID: "unplugged")

        router.reconcileSelection(with: drives)

        #expect(router.selectedDriveID == "A")
    }

    @Test("Selecting nothing when nothing was selected picks the first drive")
    func noSelectionPicksFirstDrive() {
        let router = AppRouter()

        router.reconcileSelection(with: [DriveFixture.make(serial: "A")])

        #expect(router.selectedDriveID == "A")
    }
}
