//
//  AppRouter.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Observation

/// Owns every piece of navigation state in the app.
///
/// Views ask the router to navigate rather than holding destination state
/// themselves, so that selection survives a rescan and can be driven from
/// anywhere — a list row, a keyboard shortcut, or a future notification.
@MainActor
@Observable
final class AppRouter {

    /// The drive shown in the detail pane, or `nil` when nothing is selected.
    var selectedDriveID: DriveHealth.ID?

    /// Selects a drive, or clears the selection when passed `nil`.
    ///
    /// - Parameter id: Identifier of the drive to show.
    func select(driveID id: DriveHealth.ID?) {
        selectedDriveID = id
    }

    /// Keeps the detail pane pointed at something real after a rescan.
    ///
    /// A drive can disappear between scans — an external disk is unplugged, or
    /// the debug source picker switches to a source that sees different
    /// hardware. In either case the stale selection is replaced with the first
    /// available drive rather than leaving an empty pane.
    ///
    /// - Parameter drives: The drives from the most recent scan.
    func reconcileSelection(with drives: [DriveHealth]) {
        guard !drives.isEmpty else {
            selectedDriveID = nil
            return
        }
        if let selectedDriveID, drives.contains(where: { $0.id == selectedDriveID }) {
            return
        }
        selectedDriveID = drives.first?.id
    }
}
