//
//  StatusBadge.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// A small pill pairing a status with its colour and symbol.
struct StatusBadge: View {

    let status: DriveHealthStatus

    var body: some View {
        Label(status.displayName, systemImage: status.symbolName)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(status.tint.opacity(0.15), in: .capsule)
            .foregroundStyle(status.tint)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        ForEach(DriveHealthStatus.allCases, id: \.self) { status in
            StatusBadge(status: status)
        }
    }
    .padding()
}
