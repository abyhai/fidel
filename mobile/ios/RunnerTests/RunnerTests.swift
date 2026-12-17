import Flutter
import UIKit
import XCTest

class RunnerTests: XCTestCase {

  func testApprovedApplicationIdentity() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "com.fidelkids.app")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Fidel Kids")
  }

  func testPhoneAndTabletOrientations() throws {
    // Bundle's contextual lookup resolves device-qualified keys for the host.
    // Read the packaged declarations to verify both phone and tablet contracts
    // in the same test, independent of which simulator is hosting this bundle.
    let data = try Data(contentsOf: Bundle.main.bundleURL.appendingPathComponent("Info.plist"))
    let info = try XCTUnwrap(
      try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any])
    let phone = try XCTUnwrap(info["UISupportedInterfaceOrientations"] as? [String])
    let tablet = try XCTUnwrap(info["UISupportedInterfaceOrientations~ipad"] as? [String])
    XCTAssertEqual(Set(phone), Set([
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ]))
    XCTAssertEqual(Set(tablet), Set([
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationPortraitUpsideDown",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ]))
    XCTAssertEqual(Set(try XCTUnwrap(info["UIDeviceFamily"] as? [Int])), Set([1, 2]))
  }

}
