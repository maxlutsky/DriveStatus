//
//  DriveDetailView.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

/// Everything known about one drive, led by the lifetime gauge.
struct DriveDetailView: View {

    let drive: DriveHealth

    private let metricColumns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                gauge

                if !drive.metrics.isEmpty {
                    metricsSection
                }

                specifications
                provenance
            }
            .padding(24)
            .frame(maxWidth: 720)
        }
        .frame(maxWidth: .infinity)
        .navigationTitle(drive.identity.modelName)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(drive.identity.modelName)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)

            StatusBadge(status: drive.status)
        }
    }

    private var gauge: some View {
        VStack(spacing: 16) {
            LifetimeGaugeView(lifetime: drive.lifetime, status: drive.status)
                .frame(width: 220, height: 220)

            Text(drive.status.explanation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var metricsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Details")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: metricColumns, spacing: 12) {
                ForEach(drive.metrics) { metric in
                    MetricCardView(metric: metric)
                }
            }
        }
    }

    private var specifications: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Drive")
                .font(.headline)

            VStack(spacing: 8) {
                if let capacity = drive.identity.formattedCapacity {
                    LabeledContent("Capacity", value: capacity)
                }
                LabeledContent("Connection", value: drive.identity.connection.displayName)
                LabeledContent("Medium", value: drive.identity.medium.displayName)
                LabeledContent("Location", value: DriveLocationText.of(drive.identity))
                if let bsdName = drive.identity.bsdName {
                    LabeledContent("Device", value: bsdName)
                }
                if let serial = drive.identity.serialNumber {
                    LabeledContent("Serial Number", value: serial)
                }
                if let firmware = drive.identity.firmwareRevision {
                    LabeledContent("Firmware", value: firmware)
                }
            }
            .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var provenance: some View {
        Text("Reported by \(drive.providedBy.displayName)")
            .font(.caption)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
