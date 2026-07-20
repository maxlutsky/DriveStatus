//
//  ScanFailureBanner.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import SwiftUI

/// Reports a failed scan without taking the drives already on screen away.
///
/// Needed because a failed rescan keeps the previous results, which would
/// otherwise leave stale drives on display — possibly from a different source —
/// with nothing to say the scan had failed.
struct ScanFailureBanner: View {

    let message: String
    let recovery: String?

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text(message)
                    .font(.caption)
                if let recovery {
                    Text(recovery)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(.orange.opacity(0.12))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ScanFailureBanner(
        message: "DriveStatus was denied access to the drive.",
        recovery: "DriveStatus needs the App Sandbox disabled to read SMART data."
    )
    .frame(width: 300)
}
