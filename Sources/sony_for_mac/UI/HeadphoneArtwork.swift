import AppKit
import SceneKit
import SwiftUI

// 3D model attribution:
// "Sony Wh-1000xm5" by Zalanekee (https://sketchfab.com/3d-models/sony-wh-1000xm5-5d8aea0a780b49fa89c9c205912414e3),
// licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).
// Converted to SceneKit (.scn) with custom PBR materials for all four official WH-1000XM5 finishes.

enum XM5Finish: String, CaseIterable, Identifiable {
  case silver
  case black
  case blue
  case pink

  var id: String { rawValue }

  var label: String {
    switch self {
    case .silver: return "Platinum Silver"
    case .black: return "Midnight Black"
    case .blue: return "Midnight Blue"
    case .pink: return "Smoky Pink"
    }
  }

  var swatchColor: Color {
    switch self {
    case .silver: return Color(red: 0.87, green: 0.84, blue: 0.79)
    case .black: return Color(red: 0.16, green: 0.17, blue: 0.19)
    case .blue: return Color(red: 0.18, green: 0.27, blue: 0.42)
    case .pink: return Color(red: 0.78, green: 0.66, blue: 0.64)
    }
  }

  fileprivate var shellColor: NSColor {
    switch self {
    case .silver: return NSColor(srgbRed: 0.86, green: 0.83, blue: 0.78, alpha: 1)
    case .black: return NSColor(srgbRed: 0.13, green: 0.135, blue: 0.145, alpha: 1)
    case .blue: return NSColor(srgbRed: 0.14, green: 0.21, blue: 0.33, alpha: 1)
    case .pink: return NSColor(srgbRed: 0.78, green: 0.66, blue: 0.64, alpha: 1)
    }
  }

  fileprivate var cushionColor: NSColor {
    switch self {
    case .silver: return NSColor(srgbRed: 0.78, green: 0.74, blue: 0.69, alpha: 1)
    case .black: return NSColor(srgbRed: 0.09, green: 0.095, blue: 0.105, alpha: 1)
    case .blue: return NSColor(srgbRed: 0.10, green: 0.16, blue: 0.26, alpha: 1)
    case .pink: return NSColor(srgbRed: 0.70, green: 0.57, blue: 0.55, alpha: 1)
    }
  }

  fileprivate var headbandColor: NSColor {
    switch self {
    case .silver: return NSColor(srgbRed: 0.81, green: 0.78, blue: 0.73, alpha: 1)
    case .black: return NSColor(srgbRed: 0.11, green: 0.115, blue: 0.125, alpha: 1)
    case .blue: return NSColor(srgbRed: 0.12, green: 0.18, blue: 0.29, alpha: 1)
    case .pink: return NSColor(srgbRed: 0.74, green: 0.61, blue: 0.59, alpha: 1)
    }
  }

  fileprivate var micColor: NSColor {
    switch self {
    case .silver: return NSColor(srgbRed: 0.66, green: 0.58, blue: 0.46, alpha: 1)
    case .black: return NSColor(srgbRed: 0.52, green: 0.46, blue: 0.36, alpha: 1)
    case .blue: return NSColor(srgbRed: 0.68, green: 0.58, blue: 0.44, alpha: 1)
    case .pink: return NSColor(srgbRed: 0.76, green: 0.62, blue: 0.54, alpha: 1)
    }
  }

  fileprivate var shellRoughness: CGFloat {
    switch self {
    case .silver, .pink: return 0.44
    case .blue: return 0.40
    case .black: return 0.36
    }
  }

  fileprivate var cushionRoughness: CGFloat {
    switch self {
    case .silver, .pink: return 0.62
    case .blue: return 0.58
    case .black: return 0.54
    }
  }

  fileprivate var micMetalness: CGFloat {
    switch self {
    case .silver: return 0.78
    case .black: return 0.85
    case .blue, .pink: return 0.82
    }
  }

  fileprivate var rimLightIntensity: CGFloat {
    switch self {
    case .silver: return 900
    case .black: return 1350
    case .blue: return 1200
    case .pink: return 950
    }
  }
}

/// Glowing acoustic orb and concentric soundwave rings anchored behind the 3D WH-1000XM5.
struct HeadphoneBackdrop: View {
  var ancMode: ANCMode = .noiseCancelling
  var isConnected: Bool = true
  var compact: Bool = false

  private var orbTopColor: Color {
    guard isConnected else { return Color(red: 0.62, green: 0.42, blue: 0.30) }
    switch ancMode {
    case .noiseCancelling: return Color(red: 1.0, green: 0.62, blue: 0.32)
    case .ambient: return Color(red: 1.0, green: 0.72, blue: 0.36)
    case .off: return Color(red: 0.68, green: 0.45, blue: 0.31)
    }
  }

  private var orbBottomColor: Color {
    guard isConnected else { return Color(red: 0.38, green: 0.21, blue: 0.14) }
    switch ancMode {
    case .noiseCancelling: return Color(red: 0.85, green: 0.30, blue: 0.11)
    case .ambient: return Color(red: 0.88, green: 0.41, blue: 0.13)
    case .off: return Color(red: 0.42, green: 0.22, blue: 0.14)
    }
  }

  private var ringColor: Color {
    guard isConnected else { return Color(red: 0.90, green: 0.54, blue: 0.28) }
    switch ancMode {
    case .noiseCancelling: return Color(red: 1.0, green: 0.56, blue: 0.24)
    case .ambient: return Color(red: 1.0, green: 0.68, blue: 0.30)
    case .off: return Color(red: 0.82, green: 0.52, blue: 0.34)
    }
  }

  var body: some View {
    Canvas { context, size in
      let centerX = size.width - (compact ? 78 : 160)
      let centerY = size.height / 2
      let orbRadius = min(size.height * (compact ? 0.34 : 0.37), compact ? 44 : 74)
      guard orbRadius > 0 else { return }

      // Soft ambient halo bleeding into the charcoal header
      let haloRadius = orbRadius * 2.55
      let haloOpacity = isConnected ? (ancMode == .off ? 0.18 : 0.28) : 0.12
      context.fill(
        Path(ellipseIn: CGRect(
          x: centerX - haloRadius, y: centerY - haloRadius,
          width: haloRadius * 2, height: haloRadius * 2)),
        with: .radialGradient(
          Gradient(colors: [
            ringColor.opacity(haloOpacity),
            ringColor.opacity(haloOpacity * 0.28),
            .clear,
          ]),
          center: CGPoint(x: centerX, y: centerY),
          startRadius: orbRadius * 0.65,
          endRadius: haloRadius))

      // Concentric acoustic waves
      let step: CGFloat = ancMode == .ambient ? (compact ? 8.5 : 13.5) : (compact ? 6.5 : 10.5)
      let maxRing = orbRadius * (compact ? 2.4 : 2.9)
      let baseAlpha: Double = isConnected ? (ancMode == .off ? 0.20 : 0.36) : 0.16
      var r = orbRadius + step
      while r <= maxRing {
        let progress = (r - orbRadius) / (maxRing - orbRadius)
        let alpha = baseAlpha * max(0, 1 - Double(progress))
        context.stroke(
          Path(ellipseIn: CGRect(x: centerX - r, y: centerY - r, width: r * 2, height: r * 2)),
          with: .color(ringColor.opacity(alpha)),
          lineWidth: compact ? 0.9 : 1.1)
        r += step
      }

      // Core warm acoustic orb
      context.fill(
        Path(ellipseIn: CGRect(
          x: centerX - orbRadius, y: centerY - orbRadius,
          width: orbRadius * 2, height: orbRadius * 2)),
        with: .linearGradient(
          Gradient(colors: [orbTopColor, orbBottomColor]),
          startPoint: CGPoint(x: centerX - orbRadius * 0.72, y: centerY - orbRadius * 0.72),
          endPoint: CGPoint(x: centerX + orbRadius * 0.48, y: centerY + orbRadius * 0.88)))
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
    .animation(.easeOut(duration: 0.4), value: ancMode)
    .animation(.easeOut(duration: 0.4), value: isConnected)
  }
}

/// Interactive native Metal 3D Sony WH-1000XM5 shared by the menu bar panel and dashboard.
/// Supports hover parallax, click-and-drag 360° orbit with smooth spring-back, and all four
/// official WH-1000XM5 finishes.
struct HeadphoneArtwork: View {
  var ancMode: ANCMode = .noiseCancelling
  var isConnected: Bool = true
  var compact: Bool = false

  @AppStorage("xm5Finish") private var finishRaw = XM5Finish.silver.rawValue
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovered = false

  private var finish: XM5Finish {
    XM5Finish(rawValue: finishRaw) ?? .silver
  }

  private var finishBinding: Binding<XM5Finish> {
    Binding(
      get: { XM5Finish(rawValue: finishRaw) ?? .silver },
      set: { finishRaw = $0.rawValue }
    )
  }

  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      HeadphoneSceneView(
        finish: finishBinding,
        ancMode: ancMode,
        isConnected: isConnected,
        reduceMotion: reduceMotion,
        isHovered: $hovered
      )
      .shadow(
        color: .black.opacity(0.46),
        radius: compact ? 8 : 14,
        x: 2,
        y: compact ? 5 : 9
      )

      finishSwitcher
        .padding(.trailing, compact ? 8 : 14)
        .padding(.bottom, compact ? 6 : 10)
        .opacity(hovered ? 1 : 0)
        .animation(.easeOut(duration: 0.18), value: hovered)
    }
    .onHover { isOver in
      hovered = isOver
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Sony WH-1000XM5 3D model, \(finish.label)")
  }

  private var finishSwitcher: some View {
    HStack(spacing: compact ? 5 : 6) {
      ForEach(XM5Finish.allCases) { item in
        let selected = item == finish
        Button {
          finishRaw = item.rawValue
        } label: {
          Circle()
            .fill(item.swatchColor)
            .frame(width: compact ? 8 : 10, height: compact ? 8 : 10)
            .overlay {
              Circle().strokeBorder(
                selected ? Color.white.opacity(0.95) : Color.white.opacity(0.28),
                lineWidth: selected ? 1.5 : 0.75
              )
            }
            .scaleEffect(selected ? 1.12 : 1.0)
        }
        .buttonStyle(.plain)
        .help(item.label)
        .accessibilityLabel("\(item.label) finish")
        .accessibilityAddTraits(selected ? .isSelected : [])
      }
    }
    .padding(.horizontal, compact ? 6 : 8)
    .padding(.vertical, compact ? 4 : 5)
    .background(.black.opacity(0.42), in: Capsule())
    .overlay {
      Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
    }
  }
}

// MARK: - SceneKit Metal 3D renderer

private enum XM5SceneAssets {
  static let studioEnvironment: NSImage = makeStudioEnvironmentMap()

  static func modelURL() -> URL? {
    if let url = Bundle.main.url(forResource: "sony-xm5", withExtension: "scn") {
      return url
    }
    let devURL = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Resources/sony-xm5.scn")
    return FileManager.default.fileExists(atPath: devURL.path) ? devURL : nil
  }

  private static func makeStudioEnvironmentMap() -> NSImage {
    let w = 512
    let h = 256
    let img = NSImage(size: NSSize(width: w, height: h))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
      img.unlockFocus()
      return img
    }

    let cs = CGColorSpaceCreateDeviceRGB()
    if let grad = CGGradient(
      colorsSpace: cs,
      colors: [
        CGColor(srgbRed: 0.08, green: 0.075, blue: 0.08, alpha: 1),
        CGColor(srgbRed: 0.24, green: 0.22, blue: 0.23, alpha: 1),
        CGColor(srgbRed: 0.36, green: 0.34, blue: 0.36, alpha: 1),
        CGColor(srgbRed: 0.18, green: 0.18, blue: 0.21, alpha: 1),
      ] as CFArray,
      locations: [0.0, 0.42, 0.65, 1.0]
    ) {
      ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: h), options: [])
    }

    func softbox(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat, r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
      ctx.saveGState()
      ctx.translateBy(x: cx, y: cy)
      ctx.scaleBy(x: rx, y: ry)
      if let g = CGGradient(
        colorsSpace: cs,
        colors: [
          CGColor(srgbRed: r, green: g, blue: b, alpha: a),
          CGColor(srgbRed: r, green: g, blue: b, alpha: a * 0.45),
          CGColor(srgbRed: r, green: g, blue: b, alpha: 0),
        ] as CFArray,
        locations: [0.0, 0.45, 1.0]
      ) {
        ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
      }
      ctx.restoreGState()
    }

    // Upper-left key softbox
    softbox(cx: 135, cy: 190, rx: 120, ry: 55, r: 1.0, g: 0.99, b: 0.96, a: 0.95)
    // Overhead rim strip catching the thin cylindrical headband arch
    softbox(cx: 260, cy: 235, rx: 190, ry: 28, r: 0.95, g: 0.97, b: 1.0, a: 0.80)
    // Warm orange acoustic orb bounce on the right/rear
    softbox(cx: 395, cy: 125, rx: 115, ry: 75, r: 1.0, g: 0.56, b: 0.24, a: 0.85)
    // Cool crisp fill on the far left
    softbox(cx: 45, cy: 130, rx: 60, ry: 45, r: 0.78, g: 0.88, b: 1.0, a: 0.45)

    img.unlockFocus()
    return img
  }
}

private struct HeadphoneSceneView: NSViewRepresentable {
  @Binding var finish: XM5Finish
  let ancMode: ANCMode
  let isConnected: Bool
  let reduceMotion: Bool
  @Binding var isHovered: Bool

  func makeNSView(context: Context) -> InteractiveXM5SCNView {
    let view = InteractiveXM5SCNView(frame: .zero, options: nil)
    view.onSelectFinish = { chosen in
      finish = chosen
    }
    view.onHoverChange = { over in
      if isHovered != over {
        isHovered = over
      }
    }
    view.apply(finish: finish, ancMode: ancMode, isConnected: isConnected, animated: false)
    view.reduceMotion = reduceMotion
    return view
  }

  func updateNSView(_ view: InteractiveXM5SCNView, context: Context) {
    view.onSelectFinish = { chosen in
      finish = chosen
    }
    view.onHoverChange = { over in
      if isHovered != over {
        isHovered = over
      }
    }
    view.reduceMotion = reduceMotion
    view.apply(finish: finish, ancMode: ancMode, isConnected: isConnected, animated: !reduceMotion)
  }
}

private final class InteractiveXM5SCNView: SCNView {
  var onSelectFinish: ((XM5Finish) -> Void)?
  var onHoverChange: ((Bool) -> Void)?
  var reduceMotion = false

  private let heroEuler = SCNVector3(0.14, -0.54, -0.18)
  private var modelRoot: SCNNode?
  private var rimLight: SCNLight?
  private var currentFinish: XM5Finish?
  private var currentANCMode: ANCMode?
  private var currentConnected: Bool?

  private var trackingArea: NSTrackingArea?
  private var isDragging = false
  private var lastDragPoint: NSPoint = .zero
  private var dragYaw: CGFloat = 0
  private var dragPitch: CGFloat = 0
  private var springBackWorkItem: DispatchWorkItem?

  override init(frame frameRect: NSRect, options: [String: Any]? = nil) {
    super.init(frame: frameRect, options: options)
    configureScene()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    configureScene()
  }

  private func configureScene() {
    backgroundColor = .clear
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    antialiasingMode = .multisampling4X
    allowsCameraControl = false
    rendersContinuously = false
    isPlaying = false

    let scene = SCNScene()
    scene.background.contents = NSColor.clear
    scene.lightingEnvironment.contents = XM5SceneAssets.studioEnvironment
    scene.lightingEnvironment.intensity = 1.25

    if let url = XM5SceneAssets.modelURL(),
       let loaded = try? SCNScene(url: url, options: nil),
       let root = loaded.rootNode.childNode(withName: "XM5Root", recursively: true)
    {
      root.removeFromParentNode()
      root.eulerAngles = heroEuler
      scene.rootNode.addChildNode(root)
      modelRoot = root
    }

    func addLight(
      _ type: SCNLight.LightType,
      color: NSColor,
      intensity: CGFloat,
      pos: SCNVector3
    ) -> SCNLight {
      let node = SCNNode()
      let light = SCNLight()
      light.type = type
      light.color = color
      light.intensity = intensity
      node.light = light
      node.position = pos
      if type == .directional {
        node.look(at: SCNVector3Zero)
      }
      scene.rootNode.addChildNode(node)
      return light
    }

    _ = addLight(.ambient, color: NSColor(white: 0.92, alpha: 1), intensity: 215, pos: SCNVector3Zero)
    _ = addLight(
      .directional,
      color: NSColor(srgbRed: 1.0, green: 0.98, blue: 0.95, alpha: 1),
      intensity: 1050,
      pos: SCNVector3(-3.2, 4.0, 4.2))
    rimLight = addLight(
      .directional,
      color: NSColor(srgbRed: 1.0, green: 0.55, blue: 0.24, alpha: 1),
      intensity: 900,
      pos: SCNVector3(3.8, -0.5, -2.5))
    _ = addLight(
      .directional,
      color: NSColor(srgbRed: 0.84, green: 0.91, blue: 1.0, alpha: 1),
      intensity: 520,
      pos: SCNVector3(2.8, 3.2, 2.2))

    let camNode = SCNNode()
    let cam = SCNCamera()
    cam.fieldOfView = 32
    cam.projectionDirection = .vertical
    cam.zNear = 0.1
    cam.zFar = 50
    camNode.camera = cam
    camNode.position = SCNVector3(0, -0.02, 4.55)
    scene.rootNode.addChildNode(camNode)

    self.scene = scene
    self.pointOfView = camNode
  }

  func apply(finish: XM5Finish, ancMode: ANCMode, isConnected: Bool, animated: Bool) {
    let finishChanged = currentFinish != finish
    let stateChanged = currentANCMode != ancMode || currentConnected != isConnected
    guard finishChanged || stateChanged else { return }

    currentFinish = finish
    currentANCMode = ancMode
    currentConnected = isConnected

    let updateBlock = {
      if finishChanged, let root = self.modelRoot {
        root.enumerateChildNodes { node, _ in
          guard let geom = node.geometry, let name = node.name else { return }
          for mat in geom.materials {
            mat.lightingModel = .physicallyBased
            mat.isDoubleSided = true
            switch name {
            case "xm5_shell":
              mat.diffuse.contents = finish.shellColor
              mat.roughness.contents = finish.shellRoughness
              mat.metalness.contents = 0.06
              mat.clearCoat.contents = 0.12
              mat.clearCoatRoughness.contents = 0.35
            case "xm5_cushions":
              mat.diffuse.contents = finish.cushionColor
              mat.roughness.contents = finish.cushionRoughness
              mat.metalness.contents = 0.02
            case "xm5_headband":
              mat.diffuse.contents = finish.headbandColor
              mat.roughness.contents = finish.cushionRoughness - 0.06
              mat.metalness.contents = 0.04
            case "xm5_mics", "xm5_stem_ring":
              mat.diffuse.contents = finish.micColor
              mat.roughness.contents = 0.26
              mat.metalness.contents = finish.micMetalness
            case "xm5_right_dot":
              mat.diffuse.contents = NSColor(srgbRed: 0.82, green: 0.16, blue: 0.16, alpha: 1)
              mat.roughness.contents = 0.35
              mat.metalness.contents = 0.10
            case "xm5_left_dot":
              mat.diffuse.contents = NSColor(srgbRed: 0.52, green: 0.52, blue: 0.54, alpha: 1)
              mat.roughness.contents = 0.35
              mat.metalness.contents = 0.30
            default:
              mat.diffuse.contents = NSColor(srgbRed: 0.18, green: 0.18, blue: 0.19, alpha: 1)
              mat.roughness.contents = 0.50
              mat.metalness.contents = 0.15
            }
          }
        }
      }

      // Sync warm rim light with the live orb behind the headphones
      let rimScale: CGFloat = isConnected ? (ancMode == .off ? 0.55 : 1.0) : 0.40
      self.rimLight?.intensity = finish.rimLightIntensity * rimScale
      self.rimLight?.color =
        ancMode == .ambient && isConnected
        ? NSColor(srgbRed: 1.0, green: 0.68, blue: 0.30, alpha: 1)
        : NSColor(srgbRed: 1.0, green: 0.55, blue: 0.24, alpha: 1)
      self.scene?.lightingEnvironment.intensity = isConnected ? 1.25 : 0.95
    }

    if animated {
      SCNTransaction.begin()
      SCNTransaction.animationDuration = 0.32
      SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      updateBlock()
      SCNTransaction.commit()
    } else {
      updateBlock()
    }
    needsDisplay = true
  }

  // MARK: - Pointer tracking, hover parallax & drag-to-spin

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let existing = trackingArea {
      removeTrackingArea(existing)
    }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect],
      owner: self,
      userInfo: nil)
    addTrackingArea(area)
    trackingArea = area
  }

  override func mouseEntered(with event: NSEvent) {
    onHoverChange?(true)
  }

  override func mouseExited(with event: NSEvent) {
    onHoverChange?(false)
    guard !isDragging, dragYaw == 0, dragPitch == 0 else { return }
    animateToHeroPose(duration: 0.45)
  }

  override func mouseMoved(with event: NSEvent) {
    guard !reduceMotion, !isDragging, dragYaw == 0, dragPitch == 0 else { return }
    let pt = convert(event.locationInWindow, from: nil)
    guard bounds.width > 0, bounds.height > 0 else { return }
    let nx = max(-1, min(1, (pt.x / bounds.width) * 2 - 1))
    let ny = max(-1, min(1, (pt.y / bounds.height) * 2 - 1))

    SCNTransaction.begin()
    SCNTransaction.animationDuration = 0.18
    SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
    modelRoot?.eulerAngles = SCNVector3(
      heroEuler.x - ny * 0.14,
      heroEuler.y + nx * 0.24,
      heroEuler.z - nx * 0.04
    )
    SCNTransaction.commit()
  }

  override func mouseDown(with event: NSEvent) {
    if event.clickCount == 2 {
      resetPoseImmediately()
      return
    }
    springBackWorkItem?.cancel()
    isDragging = true
    lastDragPoint = convert(event.locationInWindow, from: nil)
    NSCursor.closedHand.push()
  }

  override func mouseDragged(with event: NSEvent) {
    guard isDragging else { return }
    let pt = convert(event.locationInWindow, from: nil)
    let dx = pt.x - lastDragPoint.x
    let dy = pt.y - lastDragPoint.y
    lastDragPoint = pt

    let sensitivity: CGFloat = 0.014
    dragYaw += dx * sensitivity
    dragPitch = max(-0.85, min(0.85, dragPitch - dy * sensitivity))

    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    modelRoot?.eulerAngles = SCNVector3(
      heroEuler.x + dragPitch,
      heroEuler.y + dragYaw,
      heroEuler.z
    )
    SCNTransaction.commit()
  }

  override func mouseUp(with event: NSEvent) {
    guard isDragging else { return }
    isDragging = false
    NSCursor.pop()
    scheduleSpringBack()
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    let menu = NSMenu()
    for item in XM5Finish.allCases {
      let mi = NSMenuItem(
        title: item.label,
        action: #selector(selectFinishFromMenu(_:)),
        keyEquivalent: "")
      mi.target = self
      mi.representedObject = item.rawValue
      mi.state = (item == currentFinish) ? .on : .off
      menu.addItem(mi)
    }
    menu.addItem(.separator())
    let reset = NSMenuItem(
      title: "Reset 3D Angle",
      action: #selector(resetPoseFromMenu),
      keyEquivalent: "")
    reset.target = self
    menu.addItem(reset)
    return menu
  }

  @objc private func selectFinishFromMenu(_ sender: NSMenuItem) {
    guard let raw = sender.representedObject as? String, let chosen = XM5Finish(rawValue: raw) else { return }
    onSelectFinish?(chosen)
  }

  @objc private func resetPoseFromMenu() {
    resetPoseImmediately()
  }

  private func scheduleSpringBack() {
    springBackWorkItem?.cancel()
    let item = DispatchWorkItem { [weak self] in
      self?.resetPoseImmediately()
    }
    springBackWorkItem = item
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: item)
  }

  private func resetPoseImmediately() {
    springBackWorkItem?.cancel()
    dragYaw = 0
    dragPitch = 0
    animateToHeroPose(duration: reduceMotion ? 0 : 0.65)
  }

  private func animateToHeroPose(duration: CFTimeInterval) {
    SCNTransaction.begin()
    SCNTransaction.animationDuration = duration
    SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
    modelRoot?.eulerAngles = heroEuler
    SCNTransaction.commit()
  }
}
