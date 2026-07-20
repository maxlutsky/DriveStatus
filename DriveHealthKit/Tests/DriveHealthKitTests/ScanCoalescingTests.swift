//
//  ScanCoalescingTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

/// Counts how many times a source is actually read.
private actor ScanCounter {
    private(set) var count = 0

    func increment() {
        count += 1
    }

    /// Waits until the source has actually been read.
    ///
    /// `async let` only creates the child task; it does not guarantee the task
    /// has reached the source before the next line runs. Without this the
    /// source-change test switches sources before the first scan starts, and
    /// then both scans use the second source.
    func waitUntilRead() async {
        while count == 0 {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }
}

/// A source that records every read and takes long enough for callers to pile
/// up behind it.
private struct CountingDataSource: DriveDataSource {
    let kind: DriveDataSourceKind
    let counter: ScanCounter

    func isAvailable() async -> Bool { true }

    func loadDrives() async throws -> [DriveHealth] {
        await counter.increment()
        try? await Task.sleep(for: .milliseconds(80))
        return SimulatedDataSource.fixtures
    }
}

/// Covers the coalescing contract directly, by counting reads.
///
/// `LiveHardwareTests` exercises overlapping scans against real hardware, but it
/// can only observe the results — and eight independent successful scans return
/// the same drives as one shared scan. These tests watch the source instead, so
/// they fail if the coalescing is removed.
@Suite("Scan coalescing")
struct ScanCoalescingTests {

    @Test("Concurrent scans of the same source read it exactly once")
    func concurrentScansReadSourceOnce() async throws {
        let counter = ScanCounter()
        let service = DriveHealthService(
            source: .simulated,
            sources: [CountingDataSource(kind: .simulated, counter: counter)]
        )

        try await withThrowingTaskGroup(of: [DriveHealth].self) { group in
            for _ in 0..<8 {
                group.addTask { try await service.scanDrives() }
            }
            for try await _ in group {}
        }

        #expect(await counter.count == 1)
    }

    @Test("A scan is not shared with a caller that wants a different source")
    func doesNotShareAcrossSourceChange() async throws {
        let simulatedCounter = ScanCounter()
        let registryCounter = ScanCounter()
        let service = DriveHealthService(
            source: .simulated,
            sources: [
                CountingDataSource(kind: .simulated, counter: simulatedCounter),
                CountingDataSource(kind: .ioRegistry, counter: registryCounter)
            ]
        )

        // Start a scan, switch source while it runs, then scan again — the
        // exact sequence the settings picker produces.
        async let first = service.scanDrives()
        await simulatedCounter.waitUntilRead()
        await service.selectSource(.ioRegistry)
        async let second = service.scanDrives()
        _ = try await (first, second)

        #expect(await simulatedCounter.count == 1)

        // Zero here would mean the second caller was handed the first scan's
        // drives, showing one source's data while the picker claims another.
        #expect(await registryCounter.count == 1)
    }

    @Test("Sequential scans are not served from a finished scan")
    func sequentialScansEachReadTheSource() async throws {
        let counter = ScanCounter()
        let service = DriveHealthService(
            source: .simulated,
            sources: [CountingDataSource(kind: .simulated, counter: counter)]
        )

        _ = try await service.scanDrives()
        _ = try await service.scanDrives()

        #expect(await counter.count == 2)
    }
}
