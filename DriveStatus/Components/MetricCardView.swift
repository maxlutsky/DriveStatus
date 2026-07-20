//
//  MetricCardView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// One secondary reading, shown as a small card in the detail pane.
struct MetricCardView: View {

    let metric: DriveMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(metric.title, systemImage: metric.kind.symbolName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)

            Text(metric.formattedValue)
                .font(.title3.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(metric.indicatesFault ? .red : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 12) {
        MetricCardView(metric: DriveMetric(kind: .temperature, value: .celsius(35)))
        MetricCardView(metric: DriveMetric(kind: .powerOnHours, value: .hours(3_781)))
        MetricCardView(metric: DriveMetric(kind: .dataWritten, value: .bytes(116_398_800_000_000)))
        MetricCardView(metric: DriveMetric(kind: .mediaErrors, value: .count(12)))
    }
    .padding()
    .frame(width: 500)
}
