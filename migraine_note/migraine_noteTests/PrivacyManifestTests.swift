import XCTest

final class PrivacyManifestTests: XCTestCase {
    func testAppBundleDeclaresAppOnlyUserDefaultsAccess() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        let manifest = try XCTUnwrap(plist as? [String: Any])
        let entries = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let defaults = entries.filter {
            $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults"
        }
        XCTAssertEqual(defaults.count, 1)
        XCTAssertEqual(defaults.first?["NSPrivacyAccessedAPITypeReasons"] as? [String], ["CA92.1"])
    }
}
