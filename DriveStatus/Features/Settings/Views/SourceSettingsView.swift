//
//  SourceSettingsView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// Debug screen for switching how drive data is obtained.
///
/// Temporary, and meant to be deleted along with its view model once one source
/// proves sufficient.
struct SourceSettingsView: View {

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let viewModel = environment.sourceSettings

        Form {
            Section {
                ForEach(viewModel.allSources) { kind in
                    sourceRow(kind, isAvailable: viewModel.isAvailable(kind), selected: viewModel.selectedSource)
                }
            } header: {
                Text("Data Source")
            } footer: {
                Text("Temporary debug control for comparing how each mechanism reads your drives.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 380)
        .task { await viewModel.load() }
    }

    private func sourceRow(
        _ kind: DriveDataSourceKind,
        isAvailable: Bool,
        selected: DriveDataSourceKind
    ) -> some View {
        Button {
            Task { await environment.selectSource(kind) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selected == kind ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected == kind ? Color.accentColor : .secondary)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(kind.displayName)
                        if !isAvailable {
                            Text("Unavailable")
                                .font(.caption2)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.quaternary, in: .capsule)
                        }
                    }
                    Text(kind.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
    }
}
