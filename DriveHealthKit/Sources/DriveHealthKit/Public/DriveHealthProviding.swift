//
//  DriveHealthProviding.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// Supplies drive health readings to the app.
///
/// This is the entire surface the app is allowed to see. How a reading is
/// obtained — IOKit, an external tool, or fixtures — is an implementation detail
/// of the conforming type, and the app cannot reach those implementations.
public protocol DriveHealthProviding: Sendable {

    /// The mechanism currently selected, which may be ``DriveDataSourceKind/automatic``.
    var selectedSource: DriveDataSourceKind { get async }

    /// Scans for physical drives and reads the health of each one.
    ///
    /// - Returns: One reading per drive found, ordered worst-condition first.
    /// - Throws: ``DriveHealthError`` when no reading could be produced.
    func scanDrives() async throws -> [DriveHealth]

    /// Reports which mechanisms can actually run on this machine.
    ///
    /// Intended for the debug source picker, so unavailable options can be
    /// disabled rather than silently failing.
    ///
    /// - Returns: The kinds that are usable here, always including
    ///   ``DriveDataSourceKind/automatic``.
    func availableSources() async -> [DriveDataSourceKind]

    /// Switches the mechanism used by subsequent calls to ``scanDrives()``.
    ///
    /// - Parameter kind: The mechanism to use from now on.
    func selectSource(_ kind: DriveDataSourceKind) async
}
