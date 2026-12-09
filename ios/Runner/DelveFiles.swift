import Flutter
import QuickLook
import UIKit

/// The Files tab's iOS side (I2), on the channel name MainActivity uses
/// (`hu.csakos.delve/files`): the PDF preview's pages (`DelvePdfPages`, the
/// twin of `PdfPages.kt`), Open (Quick Look; what it cannot show, the Open
/// in… menu) and the share sheet. The downloads and the scratch folder are
/// Dart's own (`IosDeviceFiles`); the other methods of the Android channel
/// are not asked for here.
final class DelveFiles: NSObject, QLPreviewControllerDataSource {
  static let channelName = "hu.csakos.delve/files"

  private let pdf = DelvePdfPages()
  private var channel: FlutterMethodChannel?

  /// What Quick Look shows (its data source is weak: kept here).
  private var previewing: URL?

  /// The Open in… menu, kept while it is up.
  private var openIn: UIDocumentInteractionController?

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result)
    }
    self.channel = channel
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let pdf = self.pdf
    switch call.method {
    case "pdfOpen":
      guard let path = args["path"] as? String else { return Self.bad(result) }
      pdf.run({ try pdf.open(path) }, result)
    case "pdfRender":
      guard let id = (args["id"] as? NSNumber)?.intValue,
        let page = (args["page"] as? NSNumber)?.intValue,
        let width = (args["width"] as? NSNumber)?.intValue
      else { return Self.bad(result) }
      pdf.run({ try FlutterStandardTypedData(bytes: pdf.render(id, page, width)) }, result)
    case "pdfClose":
      guard let id = (args["id"] as? NSNumber)?.intValue else { return Self.bad(result) }
      pdf.run(
        {
          pdf.close(id)
          return nil
        }, result)
    case "open":
      result(open(args["uri"] as? String))
    case "share":
      share(args["uri"] as? String)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func bad(_ result: FlutterResult) {
    result(FlutterError(code: "args", message: "bad arguments", details: nil))
  }

  // MARK: - Open and Share

  /// Quick Look, else the Open in… menu; false when neither can.
  private func open(_ uri: String?) -> Bool {
    guard let url = Self.file(uri), let top = Self.top() else { return false }
    if QLPreviewController.canPreview(url as NSURL) {
      previewing = url
      let preview = QLPreviewController()
      preview.dataSource = self
      top.present(preview, animated: true)
      return true
    }
    let menu = UIDocumentInteractionController(url: url)
    openIn = menu
    return menu.presentOpenInMenu(from: Self.middle(of: top.view), in: top.view, animated: true)
  }

  /// The share sheet; on the iPad a popover in the middle of the screen.
  private func share(_ uri: String?) {
    guard let url = Self.file(uri), let top = Self.top() else { return }
    let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = Self.middle(of: top.view)
      popover.permittedArrowDirections = []
    }
    top.present(sheet, animated: true)
  }

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
    previewing == nil ? 0 : 1
  }

  func previewController(_ controller: QLPreviewController, previewItemAt index: Int)
    -> QLPreviewItem
  {
    (previewing ?? URL(fileURLWithPath: "/")) as NSURL
  }

  /// A `file://` URI of a file that is there.
  private static func file(_ uri: String?) -> URL? {
    guard let uri, let url = URL(string: uri), url.isFileURL,
      FileManager.default.fileExists(atPath: url.path)
    else { return nil }
    return url
  }

  /// The controller on top: Flutter's, or what it presents.
  private static func top() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController, !next.isBeingDismissed {
      top = next
    }
    return top
  }

  private static func middle(of view: UIView) -> CGRect {
    CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
  }
}

/// PDFs for the Files preview with Core Graphics (no library) – the iOS twin
/// of `PdfPages.kt`, with the same answers: `{id, pages: [[w, h] in points]}`
/// (as the page is shown, its rotation applied) and pages as JPEG. Everything
/// runs on one queue of its own; the answers go back on the main thread.
final class DelvePdfPages {
  /// No page bitmap larger than this on either side (memory).
  private static let maxSide: CGFloat = 4096

  private static let jpegQuality: CGFloat = 0.9

  private enum Problem: Error {
    case locked, broken, closed
  }

  private let queue = DispatchQueue(label: "hu.csakos.delve.pdf")

  /// Open documents by id; touched only on [queue].
  private var docs: [Int: CGPDFDocument] = [:]
  private var next = 1

  /// Runs [block] on the PDF queue and answers with its outcome on the main
  /// thread; an error is `pdfLocked`, `pdfBroken` or `pdfFailed`.
  func run(_ block: @escaping () throws -> Any?, _ done: @escaping FlutterResult) {
    queue.async {
      let out: Any?
      do {
        out = try block()
      } catch {
        out = FlutterError(code: Self.code(error), message: "\(error)", details: nil)
      }
      DispatchQueue.main.async { done(out) }
    }
  }

  private static func code(_ error: Error) -> String {
    switch error as? Problem {
    case .locked: return "pdfLocked"
    case .broken: return "pdfBroken"
    default: return "pdfFailed"
    }
  }

  /// Opens [path]: `{id, pages: [[width, height] in points, …]}`.
  func open(_ path: String) throws -> [String: Any] {
    guard let doc = CGPDFDocument(URL(fileURLWithPath: path) as CFURL) else {
      throw Problem.broken
    }
    // an empty user password opens many "protected" PDFs
    if doc.isEncrypted, !doc.isUnlocked, !doc.unlockWithPassword("") {
      throw Problem.locked
    }
    guard doc.numberOfPages > 0 else { throw Problem.broken }
    var sizes: [[Int]] = []
    for index in 1...doc.numberOfPages {
      guard let page = doc.page(at: index) else { throw Problem.broken }
      let shown = Self.shown(page)
      sizes.append([max(1, Int(shown.width.rounded())), max(1, Int(shown.height.rounded()))])
    }
    let id = next
    next += 1
    docs[id] = doc
    return ["id": id, "pages": sizes]
  }

  /// Page [index] (from 0) of document [id], [width] pixels wide, as JPEG.
  func render(_ id: Int, _ index: Int, _ width: Int) throws -> Data {
    guard let doc = docs[id] else { throw Problem.closed }
    guard let page = doc.page(at: index + 1) else { throw Problem.broken }
    let box = page.getBoxRect(.cropBox)
    let shown = Self.shown(page)
    guard shown.width > 0, shown.height > 0 else { throw Problem.broken }
    var w = min(max(CGFloat(width), 1), Self.maxSide)
    var h = (w * shown.height / shown.width).rounded()
    if h > Self.maxSide {
      h = Self.maxSide
      w = (h * shown.width / shown.height).rounded()
    }
    w = max(w, 1)
    h = max(h, 1)
    guard
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw Problem.broken }
    // the page draws only its content: paper is white
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: w, height: h))
    context.interpolationQuality = .high
    // a bitmap context is y-up, as PDF space is: scale to the bitmap, turn the
    // page as it is shown (clockwise), then the crop box to the origin
    context.scaleBy(x: w / shown.width, y: h / shown.height)
    switch Self.turns(page) {
    case 1:
      context.translateBy(x: 0, y: box.width)
      context.rotate(by: -.pi / 2)
    case 2:
      context.translateBy(x: box.width, y: box.height)
      context.rotate(by: .pi)
    case 3:
      context.translateBy(x: box.height, y: 0)
      context.rotate(by: .pi / 2)
    default:
      break
    }
    context.translateBy(x: -box.minX, y: -box.minY)
    context.clip(to: box)
    context.drawPDFPage(page)
    guard let image = context.makeImage(),
      let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: Self.jpegQuality)
    else { throw Problem.broken }
    return jpeg
  }

  func close(_ id: Int) {
    docs.removeValue(forKey: id)
  }

  /// Quarter turns clockwise (`/Rotate`).
  private static func turns(_ page: CGPDFPage) -> Int {
    ((Int(page.rotationAngle) % 360 + 360) % 360) / 90
  }

  /// The page's size as it is shown: the crop box, turned.
  private static func shown(_ page: CGPDFPage) -> CGSize {
    let box = page.getBoxRect(.cropBox)
    return turns(page) % 2 == 1
      ? CGSize(width: box.height, height: box.width) : box.size
  }
}
