import Flutter
import UIKit
import XCTest

class RunnerTests: XCTestCase {

  func testApprovedApplicationIdentity() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "com.fidelkids.app")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Fidel Kids")
  }

  func testApplicationSupportRemainsEligibleForOSManagedBackup() throws {
    let manager = FileManager.default
    // path_provider uses this user-domain Application Support location on iOS.
    // Create the real directory before reading its filesystem resource values.
    let support = try manager.url(
      for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true)
    let library = try manager.url(
      for: .libraryDirectory, in: .userDomainMask,
      appropriateFor: nil, create: false)
    XCTAssertEqual(
      support.standardizedFileURL.path,
      library.appendingPathComponent("Application Support", isDirectory: true).standardizedFileURL.path)
    var isDirectory: ObjCBool = false
    XCTAssertTrue(manager.fileExists(atPath: support.path, isDirectory: &isDirectory))
    XCTAssertTrue(isDirectory.boolValue)
    let values = try support.resourceValues(forKeys: [.isExcludedFromBackupKey])
    // nil/false leaves the standard location's OS-managed default in place.
    // This checks eligibility, not whether the parent enabled or completed backup.
    XCTAssertNotEqual(values.isExcludedFromBackup, true)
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
    XCTAssertEqual(info["MinimumOSVersion"] as? String, "13.0")
  }

}
