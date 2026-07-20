//
//  DriveListView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// The sidebar: every drive found, worst condition first.
struct DriveListView: View {

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var router = environment.router
        let viewModel = environment.driveList

        List(selection: $router.selectedDriveID) {
            ForEach(viewModel.drives) { drive in
                DriveRowView(drive: drive)
                    .tag(drive.id)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // Only when drives are present: with an empty list the detail pane
            // already shows the failure in full, and two copies would be noise.
            if let failure = viewModel.failure, !viewModel.drives.isEmpty {
                ScanFailureBanner(message: failure.message, recovery: failure.recovery)
            }
        }
        .overlay {
            if viewModel.isEmpty {
                ContentUnavailableView(
                    "No Drives Found",
                    systemImage: "internaldrive",
                    description: Text("Nothing was reported by the current data source.")
                )
            } else if viewModel.drives.isEmpty, viewModel.isScanning {
                ProgressView("Scanning…")
            }
        }
        .navigationTitle("Drives")
    }
}
