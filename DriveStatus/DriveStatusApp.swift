//
//  DriveStatusApp.swift
//  DriveStatus
//
//  Created by Max Lutsky on 20.07.2026.
//

import SwiftUI

@main
struct DriveStatusApp: App {

    @State private var appEnvironment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appEnvironment)
        }
        .defaultSize(width: 960, height: 640)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Refresh") {
                    Task { await appEnvironment.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(appEnvironment.driveList.isScanning)
            }
        }

        Settings {
            SourceSettingsView()
                .environment(appEnvironment)
        }
    }
}
