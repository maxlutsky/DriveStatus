//
//  DriveHealthStatus+Presentation.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import SwiftUI

extension DriveHealthStatus {

    /// Colour used for this status wherever it appears.
    var tint: Color {
        switch self {
        case .healthy: .green
        case .warning: .orange
        case .critical: .red
        case .unknown: .secondary
        }
    }

    /// SF Symbol paired with the status in badges and lists.
    var symbolName: String {
        switch self {
        case .healthy: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "xmark.octagon.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }

    /// Short sentence explaining what this status means for the drive.
    ///
    /// A `LocalizedStringResource` rather than a `String` so the text stays in
    /// the String Catalog and resolves at the point of display.
    var explanation: LocalizedStringResource {
        switch self {
        case .healthy:
            "This drive is wearing normally and reports no errors."
        case .warning:
            "This drive is running low on endurance or has logged errors. Keep a backup."
        case .critical:
            "This drive has used its rated endurance or is reporting hardware faults. Replace it."
        case .unknown:
            "This drive does not report health data through the current source."
        }
    }
}

extension DriveConnection {

    /// SF Symbol representing the bus the drive is attached through.
    var symbolName: String {
        switch self {
        case .nvme, .sata, .sas: "internaldrive"
        case .usb, .thunderbolt: "externaldrive"
        case .virtual: "opticaldiscdrive"
        case .unknown: "questionmark.folder"
        }
    }
}
