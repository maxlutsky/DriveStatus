//
//  LifetimeGaugeView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// The app's headline element: a ring showing how much drive lifetime is left,
/// from 100% down to 0%.
struct LifetimeGaugeView: View {

    let lifetime: DriveLifetime?
    let status: DriveHealthStatus

    var lineWidth: CGFloat = 16
    var showsCaption = true

    var body: some View {
        ZStack {
            Circle()
                .stroke(status.tint.opacity(0.15), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: lifetime?.remainingFraction ?? 0)
                .stroke(
                    status.tint,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.smooth, value: lifetime?.remainingPercentage)

            readout
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Remaining lifetime")
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var readout: some View {
        VStack(spacing: 2) {
            if let lifetime {
                Text(lifetime.remainingPercentage, format: .percent)
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            } else {
                Text("—")
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
            }

            if showsCaption {
                Text(lifetime == nil ? "No lifetime data" : "remaining")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var accessibilityValue: String {
        guard let lifetime else {
            return String(localized: "Not reported", comment: "Spoken when a drive reports no lifetime")
        }
        return String(
            localized: "\(lifetime.remainingPercentage) percent remaining, \(status.displayName)",
            comment: "Spoken lifetime value, such as 95 percent remaining, Healthy"
        )
    }
}

#Preview("Healthy") {
    LifetimeGaugeView(lifetime: DriveLifetime(percentageUsed: 5), status: .healthy)
        .frame(width: 200, height: 200)
        .padding()
}

#Preview("Critical") {
    LifetimeGaugeView(lifetime: DriveLifetime(percentageUsed: 98), status: .critical)
        .frame(width: 200, height: 200)
        .padding()
}

#Preview("No data") {
    LifetimeGaugeView(lifetime: nil, status: .unknown)
        .frame(width: 200, height: 200)
        .padding()
}
