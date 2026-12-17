import UIKit
import XCTest
@testable import migraine_note

@MainActor
final class JournalSymbolTests: XCTestCase {
    func testDiagramCoversEveryRegion() {
        let regions = Set(HeadViewDirection.allCases.flatMap(\.availableLocations)).union([.wholehead])
        XCTAssertEqual(regions, Set(PainLocation.allCases))
    }

    func testAppAssetsAndSymbols() throws {
        let logo = try XCTUnwrap(UIImage(named: "AppLogo"))
        XCTAssertEqual(logo.size.width, 100)
        XCTAssertEqual(logo.size.height, 100)
        for scale in [CGFloat(1), 2, 3] {
            let traits = UITraitCollection(displayScale: scale)
            let variant = try XCTUnwrap(UIImage(named: "AppLogo", in: .main, compatibleWith: traits))
            XCTAssertEqual(variant.size.width, 100)
            XCTAssertGreaterThanOrEqual(variant.scale, scale)
        }
        for symbol in AppSymbol.allCases {
            XCTAssertNotNil(UIImage(systemName: symbol.rawValue), symbol.rawValue)
        }
        for name in TriggerCategory.allCases.map(\.systemImage)
            + IllustrationAsset.allCases.map(\.sfSymbolFallback)
            + LucideIcon.allCases.map(\.sfSymbolFallback) {
            XCTAssertNotNil(UIImage(systemName: name), name)
        }
        for feature in PremiumFeature.advertisedFeatures {
            XCTAssertNotNil(UIImage(systemName: feature.icon), feature.icon)
        }
    }
}
