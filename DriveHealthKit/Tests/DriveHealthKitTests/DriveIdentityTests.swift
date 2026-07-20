//
//  DriveIdentityTests.swift
//  DriveHealthKitTests
//
//  Created by Max Lutsky.
//

import Testing
@testable import DriveHealthKit

@Suite("Drive identity")
struct DriveIdentityTests {

    @Test("A serial number identifies the drive when it has one")
    func prefersSerialNumber() {
        let identity = DriveIdentity(modelName: "Model", serialNumber: "SERIAL", bsdName: "disk3")
        #expect(identity.id == "SERIAL")
    }

    @Test("Identity falls back through BSD name to model")
    func fallsBackWhenSerialIsAbsent() {
        #expect(DriveIdentity(modelName: "Model", bsdName: "disk3").id == "disk3")
        #expect(DriveIdentity(modelName: "Model").id == "Model")
    }

    @Test("A blank serial does not become the identity")
    func blankSerialIsIgnored() {
        // A drive reporting a blank serial — common with USB enclosures that do
        // not pass one through — would otherwise take an empty identity, and two
        // such drives would collide into a single row in the list.
        let blank = DriveIdentity(modelName: "Model", serialNumber: "", bsdName: "disk5")
        let whitespace = DriveIdentity(modelName: "Model", serialNumber: "   ", bsdName: "disk6")

        #expect(blank.serialNumber == nil)
        #expect(blank.id == "disk5")
        #expect(whitespace.serialNumber == nil)
        #expect(whitespace.id == "disk6")
    }

    @Test("Two drives that report nothing useful still get distinct identities")
    func blankSerialsDoNotCollide() {
        let first = DriveIdentity(modelName: "Enclosure", serialNumber: "", bsdName: "disk5")
        let second = DriveIdentity(modelName: "Enclosure", serialNumber: "", bsdName: "disk6")

        #expect(first.id != second.id)
    }

    @Test("Surrounding whitespace is trimmed from reported fields")
    func trimsWhitespace() {
        let identity = DriveIdentity(
            modelName: "  APPLE SSD AP0512R  ",
            serialNumber: "  0ba018  ",
            firmwareRevision: " 582 ",
            bsdName: " disk0 "
        )

        #expect(identity.modelName == "APPLE SSD AP0512R")
        #expect(identity.serialNumber == "0ba018")
        #expect(identity.firmwareRevision == "582")
        #expect(identity.bsdName == "disk0")
        #expect(identity.id == "0ba018")
    }

    @Test("An empty firmware revision is reported as absent rather than blank")
    func emptyFirmwareBecomesNil() {
        #expect(DriveIdentity(modelName: "Model", firmwareRevision: "").firmwareRevision == nil)
    }
}
