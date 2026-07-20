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
            "No drive health source is available on this Mac."
        case .sourceUnavailable(let kind):
            "The \(kind.displayName) source is not available on this Mac."
        case .accessDenied:
            "DriveStatus was denied access to the drive."
        case .readFailed(let reason):
            "Could not read drive health: \(reason)"
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .noSourceAvailable:
            "Try installing smartmontools, or switch to the Simulated source in Settings."
        case .sourceUnavailable(.smartctl):
            "Install smartmontools with `brew install smartmontools`, or choose a different source in Settings."
        case .sourceUnavailable:
            "Choose a different source in Settings."
        case .accessDenied:
            "DriveStatus needs the App Sandbox disabled to read SMART data."
        case .readFailed:
            "Try scanning again. If it keeps failing, switch sources in Settings."
        }
    }
}
