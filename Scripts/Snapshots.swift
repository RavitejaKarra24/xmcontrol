import SceneKit
import SwiftUI

/// An independent executable. Never construct AppDelegate, open a window on
/// screen, start automation or connect to the headphones.
@MainActor
@main
struct Snapshots {
  static func main() throws {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    UserDefaults.standard.register(defaults: [SavedEqualizer.key: EQState.flat.bands])
    for state in ["offline", "connected", "detail", "alert"] {
      let controller = HeadphoneController()
      let defaults = UserDefaults(suiteName: UUID().uuidString)!
      let finish: XM5Finish = state == "detail" ? .blue : .silver
      defaults.register(defaults: ["xm5Finish": finish.rawValue])
      let automation = Automation(controller: controller, defaults: defaults)
      if state != "offline" {
        let simple = state == "connected"
        controller.preview(profile: simple ? .commute : nil, detailed: true)
      }
      if state == "alert" {
        controller.pendingAlert = HeadphoneAlert(messageType: 0x06, actionType: 1)
      }
      func capture(_ view: some View, _ name: String) throws {
        try render(
          view.environmentObject(controller).environmentObject(automation)
            .defaultAppStorage(defaults), name: name)
      }
      try capture(PanelView(targetHeight: state == "connected" ? 678 : nil), "panel-\(state)")
      if state != "alert" {
        try capture(MainWindowView().frame(width: 960, height: 820), "dashboard-\(state)")
      }
      if state == "detail" {
        try capture(DashboardContent().frame(width: 820).xmPaper(), "controls")
      }
    }
  }

  private static func render(_ root: some View, name: String) throws {
    let window = PrintWindow(
      contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    let host = NSHostingView(
      rootView: root.environment(\.displayScale, 2).environment(\.controlActiveState, .key))
    let size = host.fittingSize
    window.setContentSize(size)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.appearance = NSAppearance(named: .aqua)
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
    host.layoutSubtreeIfNeeded()
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2),
      pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
      isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    host.cacheDisplay(in: host.bounds, to: bitmap)

    // cacheDisplay omits CAMetalLayer. Render the very same scene and camera
    // into the view's actual bounds; also fail if the packaged model went missing.
    func sceneView(in view: NSView) -> SCNView? {
      if let scene = view as? SCNView { return scene }
      for child in view.subviews {
        if let scene = sceneView(in: child) { return scene }
      }
      return nil
    }
    guard let view = sceneView(in: host), let scene = view.scene,
      scene.rootNode.childNode(withName: "XM5Root", recursively: true) != nil,
      let camera = view.pointOfView
    else { fatalError("Missing XM5 scene") }
    var rect = view.convert(view.bounds, to: host)
    let center = NSPoint(x: rect.midX, y: rect.midY)
    let target = host.hitTest(host.convert(center, to: host.superview))
    precondition(target === view, "Model not reachable by pointer")
    let click = NSEvent.mouseEvent(
      with: .rightMouseDown, location: host.convert(center, to: nil),
      modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
      eventNumber: 0, clickCount: 1, pressure: 0)!
    let finishes = view.menu(for: click)?.items.compactMap { $0.representedObject as? String }
    precondition(finishes == XM5Finish.allCases.map(\.rawValue), "Missing model finish")
    if host.isFlipped { rect.origin.y = size.height - rect.maxY }
    let renderer = SCNRenderer(device: view.device, options: nil)
    renderer.scene = scene
    renderer.pointOfView = camera
    let model = renderer.snapshot(
      atTime: 0,
      with: CGSize(
        width: rect.width * window.backingScaleFactor,
        height: rect.height * window.backingScaleFactor),
      antialiasingMode: view.antialiasingMode)
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    // The bitmap context may already include the backing scale.
    let transform = context.cgContext.ctm
    context.cgContext.scaleBy(x: 2 / abs(transform.a), y: 2 / abs(transform.d))
    let panel = name.hasPrefix("panel")
    context.cgContext.setShadow(
      offset: CGSize(width: 4, height: panel ? -10 : -18), blur: panel ? 16 : 28,
      color: NSColor.black.withAlphaComponent(0.46).cgColor)
    model.draw(in: rect)
    NSGraphicsContext.restoreGraphicsState()
    let url = URL(fileURLWithPath: "/tmp/sony-\(name).png")
    try bitmap.representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
    print(url.path, size)
    window.close()
  }
}

// Offscreen windows can default to 1x backing even on Retina displays.
private final class PrintWindow: NSWindow {
  override var backingScaleFactor: CGFloat { 2 }
}
