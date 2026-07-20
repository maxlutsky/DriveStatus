//
//  IOKitSupport.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation
import IOKit

/// Thin wrappers over the IOKit C API.
///
/// Every function that returns an `io_service_t` hands ownership to the caller,
/// who must call `IOObjectRelease`.
enum IOKitSupport {

    /// Property key marking a service whose NVMe SMART log can be read.
    static let nvmeSMARTCapableKey = "NVMe SMART Capable"

    static func services(matching matchingDictionary: [String: Any]) -> [io_service_t] {
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            matchingDictionary as CFDictionary,
            &iterator
        )
        guard result == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var services: [io_service_t] = []
        var service = IOIteratorNext(iterator)
        while service != 0 {
            services.append(service)
            service = IOIteratorNext(iterator)
        }
        return services
    }

    /// Returns services carrying a property with the given value.
    static func services(withProperty key: String, equalTo value: Any) -> [io_service_t] {
        services(matching: [kIOPropertyMatchKey: [key: value]])
    }

    /// Returns every service of a class, such as `IOMedia`.
    static func services(ofClass className: String) -> [io_service_t] {
        guard let matching = IOServiceMatching(className) as? [String: Any] else { return [] }
        return services(matching: matching)
    }

    static func property(_ key: String, of service: io_service_t) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue()
    }

    /// Looks a property up on a service, then on its ancestors.
    ///
    /// Bus details such as `Physical Interconnect` live on the controller rather
    /// than on the drive itself, so they need a walk up the tree.
    static func inheritedProperty(_ key: String, of service: io_service_t) -> Any? {
        let options = IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
        return IORegistryEntrySearchCFProperty(service, kIOServicePlane, key as CFString, kCFAllocatorDefault, options)
    }

    static func string(_ key: String, of service: io_service_t) -> String? {
        switch property(key, of: service) {
        case let text as String: text
        case let data as Data: String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        default: nil
        }
    }

    static func integer(_ key: String, of service: io_service_t) -> Int64? {
        (property(key, of: service) as? NSNumber)?.int64Value
    }

    static func boolean(_ key: String, of service: io_service_t) -> Bool? {
        (property(key, of: service) as? NSNumber)?.boolValue
    }

    static func inheritedString(_ key: String, of service: io_service_t) -> String? {
        inheritedProperty(key, of: service) as? String
    }

    static func name(of service: io_service_t) -> String {
        var buffer = [CChar](repeating: 0, count: 128)
        guard IORegistryEntryGetName(service, &buffer) == KERN_SUCCESS else { return "" }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Finds the whole-disk `IOMedia` beneath a drive, which is where the BSD
    /// name and capacity live.
    ///
    /// - Parameter service: The drive or namespace service to search under.
    /// - Returns: The media service, which the caller must release, or `nil`.
    static func wholeMedia(under service: io_service_t) -> io_service_t? {
        var iterator: io_iterator_t = 0
        let result = IORegistryEntryCreateIterator(
            service,
            kIOServicePlane,
            IOOptionBits(kIORegistryIterateRecursively),
            &iterator
        )
        guard result == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var child = IOIteratorNext(iterator)
        while child != 0 {
            if IOObjectConformsTo(child, "IOMedia") != 0, boolean("Whole", of: child) == true {
                return child
            }
            IOObjectRelease(child)
            child = IOIteratorNext(iterator)
        }
        return nil
    }

    /// Decodes a fixed-width ASCII field from an imported C struct.
    ///
    /// NVMe identify strings are space padded and not null terminated, so both
    /// need trimming.
    ///
    /// - Parameter field: The imported field, which Swift represents as a tuple of bytes.
    /// - Returns: The trimmed string.
    static func asciiField<Field>(_ field: Field) -> String {
        withUnsafeBytes(of: field) { raw in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}
