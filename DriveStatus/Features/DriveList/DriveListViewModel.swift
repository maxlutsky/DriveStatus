//
//  DriveListViewModel.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Foundation
import Observation

/// Drives the drive list and, through the selected drive, the detail pane.
@MainActor
@Observable
final class DriveListViewModel {

    /// What the list is currently showing.
    enum Phase: Equatable {
        case idle
        case scanning
        case loaded
        case failed(message: String, recovery: String?)
    }

    private(set) var phase: Phase = .idle
    private(set) var drives: [DriveHealth] = []

    private let service: any DriveHealthProviding

    /// Creates the view model.
    ///
    /// - Parameter service: Supplies drive readings. Injected so tests and
    ///   previews can substitute a stub.
    init(service: any DriveHealthProviding) {
        self.service = service
    }

    /// Whether a scan is in flight, for the toolbar's progress indicator.
    var isScanning: Bool {
        phase == .scanning
    }

    /// Whether the empty state should replace the list.
    ///
    /// Only true once a scan has finished and found nothing: an in-progress
    /// first scan should not flash an empty state.
    var isEmpty: Bool {
        drives.isEmpty && phase == .loaded
    }

    /// The failure to display, or `nil` when the last scan succeeded.
    var failure: (message: String, recovery: String?)? {
        guard case .failed(let message, let recovery) = phase else { return nil }
        return (message, recovery)
    }

    /// Scans for drives and replaces the list with the result.
    ///
    /// Never throws: a failure becomes a ``Phase/failed(message:recovery:)``
    /// phase so the view has something to render. The previously found drives
    /// are kept on failure, so a transient error does not blank a working list.
    func scan() async {
        phase = .scanning
        do {
            drives = try await service.scanDrives()
            phase = .loaded
        } catch {
            let healthError = error as? DriveHealthError
            phase = .failed(
                message: healthError?.errorDescription ?? error.localizedDescription,
                recovery: healthError?.recoverySuggestion
            )
        }
    }

    /// Looks up a drive by identifier.
    ///
    /// - Parameter id: Identifier to find, typically the router's selection.
    /// - Returns: The matching drive, or `nil` when it is no longer present.
    func drive(withID id: DriveHealth.ID?) -> DriveHealth? {
        guard let id else { return nil }
        return drives.first { $0.id == id }
    }
}
