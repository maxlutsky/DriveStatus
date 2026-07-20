//
//  DriveHealthError.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Failures that can occur while reading drive health.
public enum DriveHealthError: Error, Sendable, Hashable {
    /// No source could produce a reading on this machine.
    case noSourceAvailable

    /// The specific source that was requested cannot run here — for example
    /// `smartctl` when smartmontools is not installed.
    case sourceUnavailable(DriveDataSourceKind)

    /// The system refused access to the drive. On macOS this almost always means
    /// the App Sandbox is enabled, which blocks the IOKit user client.
    case accessDenied

    /// A source ran but could not produce a usable reading.
    case readFailed(reason: String)
}

extension DriveHealthError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .noSourceAvailable:
            String(
                localized: "No drive health source is available on this Mac.",
                bundle: .module,
                comment: "Error shown when nothing can read drive health"
            )
        case .sourceUnavailable(let kind):
            String(
                localized: "The \(kind.displayName) source is not available on this Mac.",
                bundle: .module,
                comment: "Error shown when a chosen data source cannot run"
            )
        case .accessDenied:
            String(
                localized: "DriveStatus was denied access to the drive.",
                bundle: .module,
                comment: "Error shown when the system refuses drive access"
            )
        case .readFailed(let reason):
            String(
                localized: "Could not read drive health: \(reason)",
                bundle: .module,
                comment: "Error shown when a source ran but produced nothing usable"
            )
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .noSourceAvailable:
            String(
                localized: "Try installing smartmontools, or switch to the Simulated source in Settings.",
                bundle: .module,
                comment: "Recovery advice"
            )
        case .sourceUnavailable(.smartctl):
            String(
                localized: "Install smartmontools with `brew install smartmontools`, or choose a different source in Settings.",
                bundle: .module,
                comment: "Recovery advice when smartmontools is missing"
            )
        case .sourceUnavailable:
            String(
                localized: "Choose a different source in Settings.",
                bundle: .module,
                comment: "Recovery advice"
            )
        case .accessDenied:
            String(
                localized: "DriveStatus needs the App Sandbox disabled to read SMART data.",
                bundle: .module,
                comment: "Recovery advice when the sandbox blocks the IOKit user client"
            )
        case .readFailed:
            String(
                localized: "Try scanning again. If it keeps failing, switch sources in Settings.",
                bundle: .module,
                comment: "Recovery advice"
            )
        }
    }
}
