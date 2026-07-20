//
//  DriveRowView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// One drive in the sidebar list.
struct DriveRowView: View {

    let drive: DriveHealth

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: drive.identity.connection.symbolName)
                .font(.title2)
                .foregroundStyle(drive.status.tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(drive.identity.modelName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let lifetime = drive.lifetime {
                Text(lifetime.remainingPercentage, format: .percent)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(drive.status.tint)
            } else {
                Image(systemName: drive.status.symbolName)
                    .foregroundStyle(drive.status.tint)
            }
        }
        .padding(.vertical, 4)
    }

    private var subtitle: String {
        [
            drive.identity.formattedCapacity,
            drive.identity.connection.displayName,
            // Omitted when unreported, which is common behind a USB bridge —
            // showing "Unknown" in every external row would be noise.
            drive.identity.medium == .unknown ? nil : drive.identity.medium.displayName,
            DriveLocationText.of(drive.identity)
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }
}
