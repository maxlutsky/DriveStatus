//
//  DriveHealthService.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

/// The app's single entry point for drive health.
///
/// Owns every reading mechanism and picks between them. An actor because the
/// underlying IOKit and `Process` work is blocking and must not overlap; the
/// blocking calls themselves run on detached tasks so the actor is never held
/// for the length of a scan.
public actor DriveHealthService: DriveHealthProviding {

    public private(set) var selectedSource: DriveDataSourceKind

    private let sources: [any DriveDataSource]

    /// A scan in flight, together with the source it was started for.
    ///
    /// The NVMe SMART user client is exclusive: a second open while one is held
    /// fails outright rather than queueing. Actor isolation does not prevent
    /// that on its own, because an actor is reentrant and a second
    /// `scanDrives()` can begin while the first is suspended at an `await`.
    /// Callers arriving mid-scan therefore share this task.
    ///
    /// The source is stored alongside it because sharing is only valid when
    /// both callers want the same source — see ``scanDrives()``.
    private var activeScan: ActiveScan?

    private struct ActiveScan {
        let kind: DriveDataSourceKind
        let task: Task<[DriveHealth], any Error>
    }

    /// The order ``DriveDataSourceKind/automatic`` tries mechanisms in.
    ///
    /// Simulated is deliberately absent: falling back to fabricated drives would
    /// be worse than reporting a failure.
    private static let automaticOrder: [DriveDataSourceKind] = [.nvmeSMART, .smartctl, .ioRegistry]

    /// Creates a service.
    ///
    /// - Parameter source: The mechanism to start with. Defaults to
    ///   ``DriveDataSourceKind/automatic``, which picks the best available.
    public init(source: DriveDataSourceKind = .automatic) {
        self.init(
            source: source,
            sources: [
                NVMeSMARTDataSource(),
                SMARTCTLDataSource(),
                IORegistryDataSource(),
                SimulatedDataSource()
            ]
        )
    }

    /// Creates a service over an explicit set of mechanisms, for tests that need
    /// to observe how often a source is actually read.
    init(source: DriveDataSourceKind, sources: [any DriveDataSource]) {
        self.selectedSource = source
        self.sources = sources
    }

    public func selectSource(_ kind: DriveDataSourceKind) {
        selectedSource = kind
    }

    public func availableSources() async -> [DriveDataSourceKind] {
        var available: [DriveDataSourceKind] = [.automatic]
        for source in sources {
            if await source.isAvailable() {
                available.append(source.kind)
            }
        }
        return available
    }

    public func scanDrives() async throws -> [DriveHealth] {
        let kind = selectedSource

        if let active = activeScan {
            // Sharing is only correct when the in-flight scan is reading the
            // source the caller wants. Joining across a source change would
            // hand back the previous source's drives while the interface says
            // otherwise, which is precisely what the source picker exists to
            // make visible.
            if active.kind == kind {
                return try await active.task.value
            }
            // Different source: let the running scan finish so it releases the
            // exclusive user client before opening another.
            _ = try? await active.task.value
        }

        let scan = Task { [sources] in
            try await Self.performScan(using: sources, selecting: kind)
        }
        activeScan = ActiveScan(kind: kind, task: scan)

        defer {
            // Only retract our own scan; a later caller may already have
            // replaced it with one of their own.
            if activeScan?.task == scan { activeScan = nil }
        }
        return try await scan.value
    }

    private static func performScan(
        using sources: [any DriveDataSource],
        selecting kind: DriveDataSourceKind
    ) async throws -> [DriveHealth] {
        guard kind == .automatic else {
            guard let source = sources.first(where: { $0.kind == kind }) else {
                throw DriveHealthError.sourceUnavailable(kind)
            }
            return sortedWorstFirst(try await source.loadDrives())
        }

        // Every source is consulted and the results combined, rather than
        // stopping at the first that returns anything. The mechanisms see
        // different hardware: the NVMe path only matches drives advertising
        // `NVMe SMART Capable`, which on most Macs is the internal SSD alone,
        // so stopping there hid every external drive on the machine.
        var merged: [DriveHealth] = []
        var firstFailure: (any Error)?
        var anySucceeded = false

        for candidate in automaticOrder {
            guard let source = sources.first(where: { $0.kind == candidate }),
                  await source.isAvailable()
            else { continue }

            do {
                let drives = try await source.loadDrives()
                anySucceeded = true
                for drive in drives {
                    absorb(drive, into: &merged)
                }
            } catch {
                firstFailure = firstFailure ?? error
            }
        }

        guard anySucceeded || !merged.isEmpty else {
            throw firstFailure ?? DriveHealthError.noSourceAvailable
        }
        return sortedWorstFirst(merged)
    }

    /// Adds a reading to the merged set, combining it with any existing entry
    /// for the same physical drive.
    private static func absorb(_ drive: DriveHealth, into merged: inout [DriveHealth]) {
        guard let index = merged.firstIndex(where: { isSameDrive($0.identity, drive.identity) }) else {
            merged.append(drive)
            return
        }
        merged[index] = preferred(merged[index], drive)
    }

    /// Decides whether two readings describe the same physical drive.
    ///
    /// Sources derive identifiers differently — one may report a serial where
    /// another only has a BSD name — so matching on ``DriveHealth/id`` alone
    /// would list the same drive twice.
    private static func isSameDrive(_ lhs: DriveIdentity, _ rhs: DriveIdentity) -> Bool {
        if let left = lhs.serialNumber, let right = rhs.serialNumber {
            return left == right
        }
        if let left = lhs.bsdName, let right = rhs.bsdName {
            return left == right
        }
        return lhs.id == rhs.id
    }

    /// Keeps the more informative of two readings for the same drive.
    ///
    /// A source that reports endurance wins outright, since that is the app's
    /// headline figure; otherwise the reading carrying more detail wins. Fields
    /// the winner lacks are filled in from the loser, so a source that knows the
    /// BSD name or capacity still contributes it.
    private static func preferred(_ existing: DriveHealth, _ candidate: DriveHealth) -> DriveHealth {
        let winner: DriveHealth
        let other: DriveHealth
        switch (existing.reportsLifetime, candidate.reportsLifetime) {
        case (true, false):
            (winner, other) = (existing, candidate)
        case (false, true):
            (winner, other) = (candidate, existing)
        default:
            (winner, other) = existing.metrics.count >= candidate.metrics.count
                ? (existing, candidate)
                : (candidate, existing)
        }

        return DriveHealth(
            identity: DriveIdentity(
                modelName: winner.identity.modelName,
                serialNumber: winner.identity.serialNumber ?? other.identity.serialNumber,
                firmwareRevision: winner.identity.firmwareRevision ?? other.identity.firmwareRevision,
                bsdName: winner.identity.bsdName ?? other.identity.bsdName,
                capacityBytes: winner.identity.capacityBytes ?? other.identity.capacityBytes,
                connection: winner.identity.connection == .unknown
                    ? other.identity.connection
                    : winner.identity.connection,
                medium: winner.identity.medium == .unknown
                    ? other.identity.medium
                    : winner.identity.medium,
                isInternal: winner.identity.isInternal
            ),
            lifetime: winner.lifetime,
            status: winner.status,
            metrics: winner.metrics,
            providedBy: winner.providedBy
        )
    }

    /// Orders drives so the ones needing attention appear first: worst status,
    /// then least endurance left, then by name and identifier so that repeated
    /// scans of unchanged hardware produce the same order.
    private static func sortedWorstFirst(_ drives: [DriveHealth]) -> [DriveHealth] {
        drives.sorted { lhs, rhs in
            if lhs.status.severity != rhs.status.severity {
                return lhs.status.severity > rhs.status.severity
            }
            let leftRemaining = lhs.lifetime?.remainingPercentage ?? .max
            let rightRemaining = rhs.lifetime?.remainingPercentage ?? .max
            if leftRemaining != rightRemaining {
                return leftRemaining < rightRemaining
            }
            let byName = lhs.identity.modelName.localizedCaseInsensitiveCompare(rhs.identity.modelName)
            if byName != .orderedSame {
                return byName == .orderedAscending
            }
            // `sorted(by:)` is not a stable sort, so identical-looking drives
            // need a total order or they can swap places between scans.
            return lhs.identity.id < rhs.identity.id
        }
    }
}
