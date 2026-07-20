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

    /// The scan currently in flight, if any.
    ///
    /// The NVMe SMART user client is exclusive: a second open while one is held
    /// fails outright rather than queueing. Actor isolation alone does not
    /// prevent that, because an actor is reentrant and a second `scanDrives()`
    /// can start while the first is suspended. Callers that arrive mid-scan
    /// therefore share this task instead of starting their own.
    private var activeScan: Task<[DriveHealth], any Error>?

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
        self.selectedSource = source
        self.sources = [
            NVMeSMARTDataSource(),
            SMARTCTLDataSource(),
            IORegistryDataSource(),
            SimulatedDataSource()
        ]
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
        if let activeScan {
            return try await activeScan.value
        }

        let scan = Task { [sources, selectedSource] in
            try await Self.performScan(using: sources, selecting: selectedSource)
        }
        activeScan = scan
        defer { activeScan = nil }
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

        var firstFailure: (any Error)?
        for candidate in automaticOrder {
            guard let source = sources.first(where: { $0.kind == candidate }),
                  await source.isAvailable()
            else { continue }

            do {
                let drives = try await source.loadDrives()
                if !drives.isEmpty {
                    return sortedWorstFirst(drives)
                }
            } catch {
                firstFailure = firstFailure ?? error
            }
        }
        throw firstFailure ?? DriveHealthError.noSourceAvailable
    }

    /// Orders drives so the ones needing attention appear first: worst status,
    /// then least endurance left, then alphabetically for a stable result.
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
            return lhs.identity.modelName.localizedCaseInsensitiveCompare(rhs.identity.modelName) == .orderedAscending
        }
    }
}
