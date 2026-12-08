// driftwall – animovaná tapeta přes více displejů + offscreen renderer (PNG / MOV)
// Použití:
//   driftwall                       spustí tapetu (okna na úrovni plochy na všech EXTERNÍCH displejích)
//   driftwall --include-builtin     zahrne i vestavěný displej
//   driftwall layout              vypíše rozložení displejů jako řetězec pro --displays
//   driftwall snapshot --t 6.5 --out frame.png [--view full|scene|crop] [--displays system|"x,y,w,h;…"] [--w W --h H]
//   driftwall render --out scene.mov [--fps 30] [--seconds N] [--displays …] [--w W --h H] [--codec hevc|h264] [--gif]
//   --hero N   displej (od 1), na kterém auto ve finále zastaví (výchozí = největší)
//   Společné: --scene <cesta k scene.html>  a libovolné parametry scény: --len 1300 --speed 480 --ground 1420 --pause 5 --color white
import Cocoa
import WebKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

func arg(_ n: String) -> String? { let a = CommandLine.arguments; if let i = a.firstIndex(of: n), i + 1 < a.count { return a[i+1] }; return nil }
func flag(_ n: String) -> Bool { CommandLine.arguments.contains(n) }
func log(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().deletingLastPathComponent()
let srcDir = URL(fileURLWithPath: arg("--src") ?? exeDir.appendingPathComponent("../src").standardized.path)
let page = arg("--page") ?? "drift.html"          // drift.html (3D) | scene.html (2D v1)
// do scény se předá KAŽDÝ pár --název hodnota kromě vlastních voleb nástroje (URL parametry stránky, viz CONFIG v HTML)
let reserved: Set<String> = ["scene","src","page","include-builtin","w","h","t","out","seconds","codec","view","vx","vy","vw","vh","sw","sh"]
var extra: [String: String] = [:]
do { let a = CommandLine.arguments; var i = 1
  while i < a.count { let k = a[i]
    if k.hasPrefix("--"), i + 1 < a.count, !a[i+1].hasPrefix("--") { let name = String(k.dropFirst(2)); if !reserved.contains(name) { extra[name] = a[i+1] }; i += 2 } else { i += 1 } } }

// Vlastní schéma driftwall://local/… servíruje soubory ze src/ (ES moduly a fetch přes file:// WebKit blokuje)
final class LocalScheme: NSObject, WKURLSchemeHandler {
  static let mime = ["html":"text/html","js":"text/javascript","mjs":"text/javascript","json":"application/json","gltf":"model/gltf+json","glb":"model/gltf-binary","bin":"application/octet-stream","png":"image/png","jpg":"image/jpeg","jpeg":"image/jpeg","webp":"image/webp","css":"text/css","ktx2":"image/ktx2","wasm":"application/wasm"]
  func webView(_ w: WKWebView, start task: WKURLSchemeTask) {
    guard let url = task.request.url else { return }
    let file = srcDir.appendingPathComponent(url.path.removingPercentEncoding ?? url.path)
    guard let data = FileManager.default.contents(atPath: file.path) else {
      task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: [:])!); task.didFinish(); return }
    let type = LocalScheme.mime[file.pathExtension.lowercased()] ?? "application/octet-stream"
    task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type, "Content-Length": "\(data.count)", "Access-Control-Allow-Origin": "*"])!)
    task.didReceive(data); task.didFinish()
  }
  func webView(_ w: WKWebView, stop task: WKURLSchemeTask) {}
}
let schemeHandler = LocalScheme()
func pageURL(_ p: [String: String]) -> URL {
  var c = URLComponents(string: "driftwall://local/" + page)!
  c.queryItems = p.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
  return c.url!
}
func makeWebView(_ frame: NSRect) -> WKWebView {
  let cfg = WKWebViewConfiguration()
  cfg.suppressesIncrementalRendering = true
  cfg.setURLSchemeHandler(schemeHandler, forURLScheme: "driftwall")
  let wv = WKWebView(frame: frame, configuration: cfg)
  wv.setValue(false, forKey: "drawsBackground")
  return wv
}
extension NSScreen { var displayID: CGDirectDisplayID { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID } }
final class DesktopWindow: NSWindow {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
  override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
}
let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))

// rozložení displejů: CG souřadnice (y dolů) posunuté tak, aby levý horní roh sjednocení byl (0,0); číslováno zleva
func layoutScreens() -> [NSScreen] {
  let s = NSScreen.screens.filter { flag("--include-builtin") || CGDisplayIsBuiltin($0.displayID) == 0 }
  return s.isEmpty ? NSScreen.screens : s
}
func layoutString(_ rects: [CGRect]) -> String {
  let minX = rects.map { $0.minX }.min() ?? 0, minY = rects.map { $0.minY }.min() ?? 0
  return rects.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }.map { "\(Int($0.minX-minX)),\(Int($0.minY-minY)),\(Int($0.width)),\(Int($0.height))" }.joined(separator: ";")
}
func layoutSize(_ str: String) -> (Int, Int)? {
  let r = str.split(separator: ";").map { $0.split(separator: ",").compactMap { Double($0) } }.filter { $0.count == 4 }
  guard !r.isEmpty else { return nil }
  let x0 = r.map { $0[0] }.min()!, y0 = r.map { $0[1] }.min()!
  return (Int(r.map { $0[0]+$0[2] }.max()! - x0), Int(r.map { $0[1]+$0[3] }.max()! - y0))
}
if extra["displays"] == "system" { extra["displays"] = layoutString(layoutScreens().map { CGDisplayBounds($0.displayID) }) }

// ---------------------------------------------------------------- tapeta
final class Wallpaper: NSObject, NSApplicationDelegate {
  var wins: [NSWindow] = []
  func applicationDidFinishLaunching(_ n: Notification) {
    rebuild()
    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.rebuild() }
  }
  func rebuild() {
    wins.forEach { $0.orderOut(nil) }; wins.removeAll()
    let screens = layoutScreens()
    let b = screens.map { CGDisplayBounds($0.displayID) }        // CG souřadnice, y dolů
    let displays = layoutString(b)                                // všechna okna dostanou stejné rozložení → stejná trasa
    let minX = b.map { $0.minX }.min()!, minY = b.map { $0.minY }.min()!
    let maxX = b.map { $0.maxX }.max()!, maxY = b.map { $0.maxY }.max()!
    log("scéna (sjednocení vybraných displejů): \(Int(maxX-minX))×\(Int(maxY-minY)) px, displays=\(displays)")
    for (s, r) in zip(screens, b) {
      var p = extra
      p["displays"] = displays
      p["view"] = "crop"; p["vx"] = "\(Int(r.minX-minX))"; p["vy"] = "\(Int(r.minY-minY))"
      p["vw"] = "\(Int(r.width))"; p["vh"] = "\(Int(r.height))"; p["sw"] = "\(Int(maxX-minX))"; p["sh"] = "\(Int(maxY-minY))"
      let w = DesktopWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false, screen: s)
      w.level = desktopLevel
      w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
      w.isOpaque = true; w.backgroundColor = .black; w.hasShadow = false; w.ignoresMouseEvents = true; w.isReleasedWhenClosed = false
      let wv = makeWebView(NSRect(origin: .zero, size: s.frame.size))
      wv.autoresizingMask = [.width, .height]
      wv.load(URLRequest(url: pageURL(p)))
      w.contentView = wv
      w.setFrame(s.frame, display: true)
      w.orderFrontRegardless()
      wins.append(w)
      log("  \(s.localizedName): výřez (\(p["vx"]!),\(p["vy"]!)) \(p["vw"]!)×\(p["vh"]!)")
    }
  }
}

// ---------------------------------------------------------------- offscreen render
final class Renderer: NSObject, WKNavigationDelegate {
  // výchozí velikost = sjednocení displejů z --displays, jinak příkladové rozložení stránky (4520×1920)
  let w: Int = Int(arg("--w") ?? "") ?? layoutSize(extra["displays"] ?? "")?.0 ?? 4520
  let h: Int = Int(arg("--h") ?? "") ?? layoutSize(extra["displays"] ?? "")?.1 ?? 1920
  let fps = Int(arg("--fps") ?? "30")!
  let t0 = Double(arg("--t") ?? "0")!
  let out = URL(fileURLWithPath: arg("--out") ?? "out.mov")
  let pngOnly: Bool
  var total = 1, frame = 0
  var win: NSWindow!, wv: WKWebView!
  var writer: AVAssetWriter!, input: AVAssetWriterInput!, adaptor: AVAssetWriterInputPixelBufferAdaptor!
  // --gif (nebo --out *.gif): animovaný GIF zmenšený na --gifw px (výchozí 960), vhodný do README
  lazy var gif: Bool = flag("--gif") || out.pathExtension.lowercased() == "gif"
  let gifW = Int(arg("--gifw") ?? "960")!
  var gifDest: CGImageDestination!
  init(png: Bool) { pngOnly = png; super.init() }
  func start() {
    win = DesktopWindow(contentRect: NSRect(x: 0, y: 0, width: w, height: h), styleMask: .borderless, backing: .buffered, defer: false)
    win.level = desktopLevel; win.isOpaque = true; win.backgroundColor = .black; win.ignoresMouseEvents = true
    wv = makeWebView(NSRect(x: 0, y: 0, width: w, height: h)); wv.navigationDelegate = self
    win.contentView = wv; win.orderFrontRegardless()
    var p = extra; p["view"] = arg("--view") ?? "full"; p["freeze"] = "1"
    if p["view"] == "full" { p["sw"] = "\(w)"; p["sh"] = "\(h)" }   // crop: velikost scény zůstává z CONFIG (nebo --sw/--sh)
    if let v = arg("--vx") { p["vx"] = v }; if let v = arg("--vy") { p["vy"] = v }; if let v = arg("--vw") { p["vw"] = v }; if let v = arg("--vh") { p["vh"] = v }
    if let v = arg("--sw") { p["sw"] = v }; if let v = arg("--sh") { p["sh"] = v }
    log("rozměr \(w)×\(h); načítám \(pageURL(p).absoluteString)")
    wv.load(URLRequest(url: pageURL(p)))
  }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.begin() }
  }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { log("načtení selhalo: \(error)"); exit(1) }
  var waited = 0
  func begin() {
    wv.evaluateJavaScript("typeof isReady === 'function' ? isReady() : true") { r, _ in
      if (r as? Bool) == false && self.waited < 100 { self.waited += 1; DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.begin() }; return }
      self.begin2()
    }
  }
  func begin2() {
    wv.evaluateJavaScript("JSON.stringify(cycleInfo)") { r, _ in
      var cyc = Double(arg("--seconds") ?? "0") ?? 0
      if cyc <= 0, let s = r as? String, let d = try? JSONSerialization.jsonObject(with: s.data(using: .utf8)!) as? [String: Any] { cyc = (d["cycle"] as? Double) ?? 20 }
      if self.pngOnly { self.total = 1 } else {
        self.total = Int((cyc * Double(self.fps)).rounded())
        log("render \(self.total) snímků @ \(self.fps) fps = \(cyc) s, \(self.w)×\(self.h)")
        if self.gif { self.setupGif() } else { self.setupWriter() }
      }
      self.next()
    }
  }
  func setupGif() {
    try? FileManager.default.removeItem(at: out)
    gifDest = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, total, nil)!
    CGImageDestinationSetProperties(gifDest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
  }
  func appendGif(_ cg: CGImage) {
    let gw = gifW, gh = Int((Double(h) * Double(gifW) / Double(w)).rounded())
    let ctx = CGContext(data: nil, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: gw, height: gh))
    CGImageDestinationAddImage(gifDest, ctx.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / Double(fps)]] as CFDictionary)
  }
  func setupWriter() {
    try? FileManager.default.removeItem(at: out)
    writer = try! AVAssetWriter(outputURL: out, fileType: .mov)
    let codec: AVVideoCodecType = (arg("--codec") ?? "hevc") == "h264" ? .h264 : .hevc
    let settings: [String: Any] = [AVVideoCodecKey: codec, AVVideoWidthKey: w, AVVideoHeightKey: h,
      AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 18_000_000, AVVideoExpectedSourceFrameRateKey: fps, AVVideoMaxKeyFrameIntervalKey: fps * 2]]
    input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
    writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
  }
  func next() {
    if frame >= total { finish(); return }
    let t = t0 + Double(frame) / Double(fps)
    wv.evaluateJavaScript("JSON.stringify(renderAt(\(t)))") { res, err in
      if let err = err { log("JS chyba: \(err)"); exit(1) }
      if self.frame == 0, let r = res as? String { log("stav: \(r)") }
      let cfg = WKSnapshotConfiguration()
      cfg.rect = CGRect(x: 0, y: 0, width: self.w, height: self.h)
      cfg.snapshotWidth = NSNumber(value: self.w)
      cfg.afterScreenUpdates = true
      self.wv.takeSnapshot(with: cfg) { img, err in
        guard let img = img, let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { log("snapshot selhal: \(String(describing: err))"); exit(1) }
        if self.pngOnly {
          let rep = NSBitmapImageRep(cgImage: cg)
          try! rep.representation(using: .png, properties: [:])!.write(to: self.out)
          log("PNG \(cg.width)×\(cg.height) → \(self.out.path)"); exit(0)
        }
        if self.gif { self.appendGif(cg) } else { self.append(cg) }
        self.frame += 1
        if self.frame % 30 == 0 { log("  \(self.frame)/\(self.total)") }
        self.next()
      }
    }
  }
  func append(_ cg: CGImage) {
    while !input.isReadyForMoreMediaData { RunLoop.current.run(until: Date().addingTimeInterval(0.005)) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    guard let buf = pb else { log("pixel buffer selhal"); exit(2) }
    CVPixelBufferLockBaseAddress(buf, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: w, height: h, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    CVPixelBufferUnlockBaseAddress(buf, [])
    adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
  }
  func finish() {
    if gif { let ok = CGImageDestinationFinalize(gifDest); log("hotovo: \(out.path) (\(ok ? "OK" : "chyba"))"); exit(ok ? 0 : 1) }
    input.markAsFinished()
    writer.finishWriting { log("hotovo: \(self.out.path) (\(self.writer.status.rawValue == 2 ? "OK" : "chyba \(String(describing: self.writer.error))"))"); exit(0) }
  }
}

// ---------------------------------------------------------------- main
let app = NSApplication.shared
let mode = CommandLine.arguments.dropFirst().first ?? ""
if mode == "layout" {
  let screens = layoutScreens()
  for s in screens { let r = CGDisplayBounds(s.displayID); log("  \(s.localizedName): \(Int(r.width))×\(Int(r.height)) @ (\(Int(r.minX)),\(Int(r.minY)))") }
  print(layoutString(screens.map { CGDisplayBounds($0.displayID) }))
  exit(0)
}
if mode == "snapshot" || mode == "render" {
  app.setActivationPolicy(.prohibited)
  let r = Renderer(png: mode == "snapshot")
  r.start()
  app.run()
} else {
  app.setActivationPolicy(.accessory)
  let d = Wallpaper()
  app.delegate = d
  signal(SIGINT) { _ in exit(0) }; signal(SIGTERM) { _ in exit(0) }
  app.run()
}
