//
//  SMARTCTLDataSource.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Reads drive health by shelling out to `smartctl` from smartmontools.
///
/// Slower and less dependable than the IOKit path — it needs a tool most users
/// have never installed — but it reaches SATA and USB drives that the NVMe
/// interface does not, and it is a useful second opinion while the debug source
/// picker is in place.
struct SMARTCTLDataSource: DriveDataSource {

    var kind: DriveDataSourceKind { .smartctl }

    func isAvailable() async -> Bool {
        await Task.detached(priority: .utility) { Self.executable != nil }.value
    }

    func loadDrives() async throws -> [DriveHealth] {
        try await Task.detached(priority: .userInitiated) {
            try Self.scan()
        }.value
    }
}

extension SMARTCTLDataSource {

    /// NVMe reports throughput in 512,000-byte units, per the specification.
    private static let dataUnitBytes: UInt64 = 512_000

    /// Normalized ATA attributes that encode remaining endurance, most
    /// trustworthy first. Vendors disagree on which they populate, so all are
    /// tried; the normalized value counts down from 100.
    private static let ataEnduranceAttributeIDs = [231, 202, 177, 233, 173]

    /// Attribute IDs are not unique across vendors, so the reported name has to
    /// agree before a value is believed. Attribute 231 is `SSD_Life_Left` on
    /// some controllers and `Temperature_Celsius` on others, and 173 is
    /// `Wear_Leveling_Count` on some but `Average_Block-Erase_Count` on others.
    private static let ataEnduranceNameFragments = ["life", "wear"]

    private static var executable: URL? {
        CommandRunner.locate([
            "/opt/homebrew/sbin/smartctl",
            "/opt/homebrew/bin/smartctl",
            "/usr/local/sbin/smartctl",
            "/usr/local/bin/smartctl",
            "/usr/sbin/smartctl"
        ])
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    private static func scan() throws -> [DriveHealth] {
        guard let executable else {
            throw DriveHealthError.sourceUnavailable(.smartctl)
        }

        let scanData = try CommandRunner.run(executable, arguments: ["--json", "--scan"])
        guard let scanOutput = try? decoder.decode(ScanOutput.self, from: scanData),
              let devices = scanOutput.devices, !devices.isEmpty
        else {
            throw DriveHealthError.readFailed(reason: "smartctl found no devices.")
        }

        let drives = devices.compactMap { device -> DriveHealth? in
            var arguments = ["--json", "-a", device.name]
            if let type = device.type {
                arguments.append(contentsOf: ["-d", type])
            }
            guard let data = try? CommandRunner.run(executable, arguments: arguments),
                  let output = try? decoder.decode(DeviceOutput.self, from: data)
            else { return nil }
            return makeHealth(from: output, deviceName: device.name)
        }

        guard !drives.isEmpty else {
            throw DriveHealthError.readFailed(reason: "smartctl could not read any device.")
        }
        return drives
    }

    private static func makeHealth(from output: DeviceOutput, deviceName: String) -> DriveHealth {
        let connection = connection(from: output.device)
        let identity = DriveIdentity(
            modelName: output.modelName ?? deviceName,
            serialNumber: output.serialNumber,
            firmwareRevision: output.firmwareVersion,
            bsdName: bsdName(from: output.device?.name ?? deviceName),
            capacityBytes: output.userCapacity?.bytes,
            connection: connection,
            medium: DriveMedium(rotationRate: output.rotationRate),
            isInternal: connection != .usb && connection != .thunderbolt
        )

        if let log = output.nvmeSmartHealthInformationLog {
            return makeNVMeHealth(identity: identity, log: log, output: output)
        }
        return makeATAHealth(identity: identity, output: output)
    }

    private static func makeNVMeHealth(
        identity: DriveIdentity,
        log: NVMeLog,
        output: DeviceOutput
    ) -> DriveHealth {
        let lifetime = log.percentageUsed.map {
            DriveLifetime(
                percentageUsed: $0,
                availableSparePercentage: log.availableSpare,
                availableSpareThresholdPercentage: log.availableSpareThreshold
            )
        }

        let mediaErrors = log.mediaErrors ?? 0
        var status = DriveHealthStatus.evaluate(
            lifetime: lifetime,
            criticalWarning: log.criticalWarning ?? 0,
            mediaErrors: mediaErrors
        )
        if output.smartStatus?.passed == false { status = .critical }

        var metrics: [DriveMetric] = []
        if let temperature = log.temperature ?? output.temperature?.current {
            metrics.append(DriveMetric(kind: .temperature, value: .celsius(temperature)))
        }
        if let hours = log.powerOnHours ?? output.powerOnTime?.hours {
            metrics.append(DriveMetric(kind: .powerOnHours, value: .hours(hours)))
        }
        if let cycles = log.powerCycles ?? output.powerCycleCount {
            metrics.append(DriveMetric(kind: .powerCycles, value: .count(cycles)))
        }
        if let written = log.dataUnitsWritten {
            metrics.append(DriveMetric(kind: .dataWritten, value: .bytes(written &* dataUnitBytes)))
        }
        if let read = log.dataUnitsRead {
            metrics.append(DriveMetric(kind: .dataRead, value: .bytes(read &* dataUnitBytes)))
        }
        if let shutdowns = log.unsafeShutdowns {
            metrics.append(DriveMetric(kind: .unsafeShutdowns, value: .count(shutdowns)))
        }
        if let spare = log.availableSpare {
            metrics.append(DriveMetric(kind: .availableSpare, value: .percentage(spare)))
        }
        metrics.append(DriveMetric(kind: .mediaErrors, value: .count(mediaErrors)))
        if let entries = log.numErrLogEntries {
            metrics.append(DriveMetric(kind: .errorLogEntries, value: .count(entries)))
        }

        return DriveHealth(
            identity: identity,
            lifetime: lifetime,
            status: status,
            metrics: metrics,
            providedBy: .smartctl
        )
    }

    /// Reads remaining endurance from ATA SMART attributes.
    ///
    /// Returns `nil` rather than guessing: this is the fallback path for every
    /// non-NVMe device, including mechanical disks, and a wrong answer here
    /// becomes the app's headline number.
    private static func ataLifetime(from output: DeviceOutput) -> DriveLifetime? {
        // A non-zero rotation rate is a spinning disk. It has no rated write
        // endurance, so any attribute that looks like one is a coincidence.
        guard (output.rotationRate ?? 0) == 0 else { return nil }

        let attributes = output.ataSmartAttributes?.table ?? []
        for id in ataEnduranceAttributeIDs {
            guard let attribute = attributes.first(where: { $0.id == id }),
                  let name = attribute.name?.lowercased(),
                  ataEnduranceNameFragments.contains(where: name.contains),
                  let normalized = attribute.value
            else { continue }
            return DriveLifetime(remainingPercentage: normalized)
        }
        return nil
    }

    private static func makeATAHealth(identity: DriveIdentity, output: DeviceOutput) -> DriveHealth {
        let lifetime = ataLifetime(from: output)

        var status = DriveHealthStatus.evaluate(lifetime: lifetime)
        if output.smartStatus?.passed == false { status = .critical }

        var metrics: [DriveMetric] = []
        if let temperature = output.temperature?.current {
            metrics.append(DriveMetric(kind: .temperature, value: .celsius(temperature)))
        }
        if let hours = output.powerOnTime?.hours {
            metrics.append(DriveMetric(kind: .powerOnHours, value: .hours(hours)))
        }
        if let cycles = output.powerCycleCount {
            metrics.append(DriveMetric(kind: .powerCycles, value: .count(cycles)))
        }

        return DriveHealth(
            identity: identity,
            lifetime: lifetime,
            status: status,
            metrics: metrics,
            providedBy: .smartctl
        )
    }

    /// Works out which bus a drive is attached through.
    ///
    /// `smartctl` reports `protocol` as the drive's own command set — `ATA` or
    /// `NVMe` even when it sits behind a USB bridge — so only `type`, which
    /// names the bridge driver such as `usbjmicron`, distinguishes an external
    /// disk from an internal one.
    private static func connection(from device: DeviceOutput.DeviceInfo?) -> DriveConnection {
        let type = device?.type?.lowercased() ?? ""
        if type.contains("usb") { return .usb }
        return DriveConnection(rawDescription: device?.protocol ?? type)
    }

    /// Extracts `disk0` from a path like `/dev/disk0`. On macOS `smartctl`
    /// often reports an IORegistry path instead, which yields no BSD name.
    private static func bsdName(from deviceName: String) -> String? {
        guard deviceName.hasPrefix("/dev/") else { return nil }
        return String(deviceName.dropFirst("/dev/".count))
    }
}

// MARK: - smartctl JSON payloads

extension SMARTCTLDataSource {

    fileprivate struct ScanOutput: Decodable {
        struct Device: Decodable {
            let name: String
            let type: String?
        }
        let devices: [Device]?
    }

    fileprivate struct NVMeLog: Decodable {
        let criticalWarning: UInt8?
        let temperature: Double?
        let availableSpare: Int?
        let availableSpareThreshold: Int?
        let percentageUsed: Int?
        let dataUnitsRead: UInt64?
        let dataUnitsWritten: UInt64?
        let powerCycles: UInt64?
        let powerOnHours: UInt64?
        let unsafeShutdowns: UInt64?
        let mediaErrors: UInt64?
        let numErrLogEntries: UInt64?
    }

    fileprivate struct DeviceOutput: Decodable {
        struct DeviceInfo: Decodable {
            let name: String?
            let type: String?
            let `protocol`: String?
        }
        struct Capacity: Decodable {
            let bytes: Int64?
        }
        struct SmartStatus: Decodable {
            let passed: Bool?
        }
        struct Temperature: Decodable {
            let current: Double?
        }
        struct PowerOnTime: Decodable {
            let hours: UInt64?
        }
        struct ATASmartAttributes: Decodable {
            struct Entry: Decodable {
                let id: Int
                let name: String?
                let value: Int?
                let worst: Int?
                let thresh: Int?
            }
            let table: [Entry]?
        }

        let modelName: String?
        let serialNumber: String?
        let firmwareVersion: String?

        /// Zero for solid-state media, otherwise the platter speed in RPM.
        let rotationRate: Int?

        let device: DeviceInfo?
        let userCapacity: Capacity?
        let smartStatus: SmartStatus?
        let temperature: Temperature?
        let powerOnTime: PowerOnTime?
        let powerCycleCount: UInt64?
        let nvmeSmartHealthInformationLog: NVMeLog?
        let ataSmartAttributes: ATASmartAttributes?
    }
}
