//
//  DriveDataSource.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// One mechanism for reading drive health.
///
/// Deliberately internal. `DriveHealthService` is the only type that holds
/// conformers, which is what keeps the app from depending on how any particular
/// reading was obtained.
protocol DriveDataSource: Sendable {

    /// Identifies this mechanism to the debug source picker.
    var kind: DriveDataSourceKind { get }

    /// Whether this mechanism can run on the current machine.
    ///
    /// Must not throw and must be cheap: the source picker calls this for every
    /// source each time it appears.
    func isAvailable() async -> Bool

    /// Reads every drive this mechanism can see.
    ///
    /// - Returns: One reading per drive, in whatever order the mechanism found them.
    /// - Throws: ``DriveHealthError`` when the mechanism cannot produce readings.
    func loadDrives() async throws -> [DriveHealth]
}
