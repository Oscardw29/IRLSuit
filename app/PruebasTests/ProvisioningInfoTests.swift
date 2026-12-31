import Foundation
import XCTest
@testable import Pruebas

final class ProvisioningInfoTests: XCTestCase {
    private let plist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
    <key>Name</key><string>AltStore</string>
    <key>ExpirationDate</key><date>2027-01-07T12:00:00Z</date>
    </dict></plist>
    """

    func testReadsExpirationFromSignedBlob() throws {
        // Un .mobileprovision es un plist rodeado de la firma, en binario.
        let blob = Data([0x30, 0x82, 0xFF, 0x00, 0xC3]) + Data(plist.utf8) + Data([0xA0, 0x00, 0xFE, 0x9D])
        let info = try XCTUnwrap(ProvisioningInfo(mobileprovision: blob))
        XCTAssertEqual(info.expiration, ISO8601DateFormatter().date(from: "2027-01-07T12:00:00Z"))
    }

    func testReturnsNilWithoutPlist() {
        XCTAssertNil(ProvisioningInfo(mobileprovision: Data([0x30, 0x82, 0xFF])))
        XCTAssertNil(ProvisioningInfo(mobileprovision: Data()))
    }

    func testReturnsNilWithoutExpirationDate() {
        let other = "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict></dict></plist>"
        XCTAssertNil(ProvisioningInfo(mobileprovision: Data(other.utf8)))
    }
}
