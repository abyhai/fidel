import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var documentChannel: FlutterMethodChannel?
  private var exportingDocument = false
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let started = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "fidelkids/local_documents", binaryMessenger: controller.binaryMessenger)
      documentChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "export" else { result(FlutterMethodNotImplemented); return }
        self?.exportDocument(call.arguments, result: result)
      }
    }
    return started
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
