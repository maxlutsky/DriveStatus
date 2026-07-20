//
//  RootView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// The main window: drives on the left, the selected drive's health on the right.
struct RootView: View {

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let viewModel = environment.driveList

        NavigationSplitView {
            DriveListView()
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
            detail(for: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await environment.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isScanning)
                .keyboardShortcut("r", modifiers: .command)
            }

            ToolbarItem(placement: .primaryAction) {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .task { await environment.start() }
    }

    @ViewBuilder
    private func detail(for viewModel: DriveListViewModel) -> some View {
        if let drive = viewModel.drive(withID: environment.router.selectedDriveID) {
            DriveDetailView(drive: drive)
        } else if let failure = viewModel.failure, viewModel.drives.isEmpty {
            ContentUnavailableView {
                Label("Cannot Read Drives", systemImage: "exclamationmark.triangle")
            } description: {
                VStack(spacing: 8) {
                    Text(failure.message)
                    if let recovery = failure.recovery {
                        Text(recovery)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            } actions: {
                Button("Try Again") {
                    Task { await environment.refresh() }
                }
            }
        } else if viewModel.isScanning {
            ProgressView("Scanning drives…")
        } else {
            ContentUnavailableView(
                "Select a Drive",
                systemImage: "internaldrive",
                description: Text("Choose a drive to see how much lifetime it has left.")
            )
        }
    }
}
