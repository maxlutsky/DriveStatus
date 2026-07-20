//
//  DriveMedium.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// The kind of storage medium behind a drive.
///
/// Often genuinely unknown. USB bridges routinely decline to report it — macOS
/// itself falls back to "Info not available" for such drives — so ``unknown``
/// is a normal outcome rather than a failure, and no drive is hidden on the
/// strength of it.
public enum DriveMedium: String, Sendable, Hashable, CaseIterable {
    case solidState
    case rotational
    case unknown

    /// Name suitable for display in the interface.
    public var displayName: String {
        switch self {
        case .solidState:
            String(localized: "Solid State", bundle: .module, comment: "Storage medium")
        case .rotational:
            String(localized: "Hard Disk", bundle: .module, comment: "Storage medium, a spinning disk")
        case .unknown:
            String(localized: "Unknown", bundle: .module, comment: "Storage medium that was not reported")
        }
    }

    /// Whether a drive of this medium has a rated write endurance to report.
    ///
    /// A spinning disk has none, so a lifetime percentage against one would be
    /// meaningless no matter what its SMART attributes happen to contain.
    public var hasWriteEndurance: Bool {
        self == .solidState
    }

    /// Creates a medium from an IOKit `Medium Type` property value.
    ///
    /// - Parameter rawDescription: The reported value, such as `"Solid State"`.
    public init(rawDescription: String?) {
        guard let normalized = rawDescription?.lowercased() else {
            self = .unknown
            return
        }
        if normalized.contains("solid") {
            self = .solidState
        } else if normalized.contains("rotational") || normalized.contains("hard") {
            self = .rotational
        } else {
            self = .unknown
        }
    }

    /// Creates a medium from a reported platter speed.
    ///
    /// - Parameter rotationRate: `smartctl`'s `rotation_rate`: zero for solid
    ///   state media, the speed in RPM otherwise, and `nil` when unreported.
    public init(rotationRate: Int?) {
        switch rotationRate {
        case .none: self = .unknown
        case .some(0): self = .solidState
        default: self = .rotational
        }
    }
}
