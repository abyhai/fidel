import Flutter
import UIKit
import XCTest

class RunnerTests: XCTestCase {

  func testApprovedApplicationIdentity() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "com.fidelkids.app")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Fidel Kids")
  }

  func testPhoneAndTabletOrientations() {
    let phone = Bundle.main.object(forInfoDictionaryKey: "UISupportedInterfaceOrientations") as? [String]
    let tablet = Bundle.main.object(forInfoDictionaryKey: "UISupportedInterfaceOrientations~ipad") as? [String]
    XCTAssertEqual(Set(phone ?? []), Set([
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ]))
    XCTAssertEqual(Set(tablet ?? []), Set([
      "UIInterfaceOrientationPortrait",
      "UIInterfaceOrientationPortraitUpsideDown",
      "UIInterfaceOrientationLandscapeLeft",
      "UIInterfaceOrientationLandscapeRight",
    ]))
  }

}
