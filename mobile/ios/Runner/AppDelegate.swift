import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var documentChannel: FlutterMethodChannel?
  private var purchaseJournalChannel: FlutterMethodChannel?
  private var exportingDocument = false
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let started = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let controller = window?.rootViewController as? FlutterViewController {
      let journal = FlutterMethodChannel(name: "fidelkids/purchase_journal", binaryMessenger: controller.binaryMessenger)
      purchaseJournalChannel = journal
      journal.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(FlutterError(code: "unavailable", message: "Purchase recovery is unavailable", details: nil)); return
        }
        self.purchaseJournal(call, result: result)
      }
      let channel = FlutterMethodChannel(name: "fidelkids/local_documents", binaryMessenger: controller.binaryMessenger)
      documentChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "export" else { result(FlutterMethodNotImplemented); return }
        self?.exportDocument(call.arguments, result: result)
      }
    }
    return started
  }

  private func purchaseJournal(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard ["read", "mark", "clear"].contains(call.method) else {
      result(FlutterMethodNotImplemented); return
    }
    guard call.arguments == nil else {
      result(FlutterError(code: "unavailable", message: "Purchase recovery is unavailable", details: nil)); return
    }
    do {
      let manager = FileManager.default
      let support = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      var directory = support.appendingPathComponent("fidel-purchase-recovery-v1", isDirectory: true)
      try manager.createDirectory(at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
      var values = URLResourceValues(); values.isExcludedFromBackup = true
      try directory.setResourceValues(values)
      let marker = directory.appendingPathComponent("pending")
      switch call.method {
      case "read":
        // Any existing marker, including malformed content, blocks new purchases.
        result(manager.fileExists(atPath: marker.path))
      case "mark":
        try Data([1]).write(to: marker, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        result(true)
      case "clear":
        if manager.fileExists(atPath: marker.path) { try manager.removeItem(at: marker) }
        result(true)
      default: result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "unavailable", message: "Purchase recovery is unavailable", details: nil))
    }
  }

  private func exportDocument(_ arguments: Any?, result: @escaping FlutterResult) {
    guard !exportingDocument,
      let args = arguments as? [String: Any],
      let filename = args["filename"] as? String,
      filename.range(of: "^fidel-[a-z0-9-]{1,60}\\.(pdf|json)$", options: .regularExpression) != nil,
      let mime = args["mime"] as? String,
      ["application/pdf", "application/json"].contains(mime),
      let bytes = args["bytes"] as? FlutterStandardTypedData,
      !bytes.data.isEmpty, bytes.data.count <= 8 * 1024 * 1024,
      var presenter = window?.rootViewController
    else { result(FlutterError(code: "unavailable", message: "Document export is unavailable", details: nil)); return }
    while let presented = presenter.presentedViewController { presenter = presented }
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let url = directory.appendingPathComponent(filename)
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try bytes.data.write(to: url, options: .atomic)
      var values = URLResourceValues(); values.isExcludedFromBackup = true
      var resource = url; try resource.setResourceValues(values)
    } catch {
      try? FileManager.default.removeItem(at: directory)
      result(FlutterError(code: "unavailable", message: "The document could not be prepared", details: nil)); return
    }
    exportingDocument = true
    let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
      popover.permittedArrowDirections = []
    }
    sheet.completionWithItemsHandler = { [weak self] _, completed, _, error in
      try? FileManager.default.removeItem(at: directory)
      self?.exportingDocument = false
      if error != nil { result(FlutterError(code: "unavailable", message: "The document could not be exported", details: nil)) }
      else { result(completed ? "exported" : "cancelled") }
    }
    presenter.present(sheet, animated: !UIAccessibility.isReduceMotionEnabled)
  }
}
