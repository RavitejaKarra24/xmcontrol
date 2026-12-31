import SwiftUI

/// Loose prints ship alongside the SceneKit model. SwiftPM's unbundled executable
/// uses the same files from the checkout during development.
enum Landscape: String, CaseIterable {
  case orchard
  case lakeWindow = "off"
  case grove = "near"
  case valley = "mid"
  case afterglow = "far"

  private static let images = Dictionary(
    uniqueKeysWithValues: allCases.compactMap { scene -> (Landscape, Image)? in
      let url =
        Bundle.main.url(forResource: scene.rawValue, withExtension: "jpg", subdirectory: "Art")
        ?? URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Art/\(scene.rawValue).jpg")
      guard let image = NSImage(contentsOf: url) else { return nil }
      return (scene, Image(nsImage: image))
    })

  var painting: some View {
    XMTheme.ink
      .overlay {
        Self.images[self]?.resizable().interpolation(.high).scaledToFill()
      }
      .overlay {
        if self == .valley { rotors }
      }
      .clipped()
      .accessibilityHidden(true)
      .allowsHitTesting(false)
  }

  // Sfera's summer print has bare towers. Match the center crop in source pixels.
  private var rotors: some View {
    Canvas { context, size in
      let scale = max(size.width / 1264, size.height / 848)
      context.translateBy(x: (size.width - 1264 * scale) / 2, y: (size.height - 848 * scale) / 2)
      context.scaleBy(x: scale, y: scale)
      let hubs: [(CGFloat, CGFloat, CGFloat)] = [
        (738, 489, 13), (782, 480, 20), (848, 458, 29), (924, 434, 36),
      ]
      for (x, y, radius) in hubs {
        var rotor = context
        rotor.translateBy(x: x, y: y)
        rotor.rotate(by: .radians(Double(radius)))
        rotor.scaleBy(x: radius, y: radius)
        var blade = Path()
        blade.move(to: .zero)
        blade.addQuadCurve(to: CGPoint(x: 1, y: 0), control: CGPoint(x: 0.22, y: -0.14))
        blade.addQuadCurve(to: .zero, control: CGPoint(x: 0.31, y: 0.1))
        for _ in 0..<3 {
          rotor.fill(blade, with: .color(.white))
          rotor.rotate(by: .degrees(120))
        }
      }
    }
  }
}

struct OrchardHorizon: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.move(to: .zero)
    path.addLine(to: CGPoint(x: rect.maxX, y: 0))
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 16))
    path.addQuadCurve(
      to: CGPoint(x: 0, y: rect.maxY - 16), control: CGPoint(x: rect.midX, y: rect.maxY + 16))
    path.closeSubpath()
    return path
  }
}

/// A cherry blossom from the canopy, repeated in miniature on the title sprigs.
struct Blossom: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let r = min(rect.width, rect.height) / 2
    for i in 0..<5 {
      let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
        .rotated(by: CGFloat(i) * 2 * .pi / 5).scaledBy(x: r, y: r)
      var petal = Path()
      petal.move(to: CGPoint(x: 0, y: -0.18))
      petal.addCurve(
        to: CGPoint(x: -0.13, y: -1), control1: CGPoint(x: -0.4, y: -0.36),
        control2: CGPoint(x: -0.47, y: -0.9))
      petal.addLine(to: CGPoint(x: 0, y: -0.8))
      petal.addLine(to: CGPoint(x: 0.13, y: -1))
      petal.addCurve(
        to: CGPoint(x: 0, y: -0.18), control1: CGPoint(x: 0.47, y: -0.9),
        control2: CGPoint(x: 0.4, y: -0.36))
      path.addPath(petal, transform: transform)
    }
    return path
  }
}

struct OrchardSprig: View {
  var body: some View {
    Canvas { context, _ in
      var stem = Path()
      stem.move(to: CGPoint(x: 7, y: 8))
      stem.addQuadCurve(to: CGPoint(x: 46, y: 12), control: CGPoint(x: 24, y: 18))
      context.stroke(stem, with: .color(XMTheme.brass), lineWidth: 1)
      for i in 0..<5 {
        let x = CGFloat(i * 5 + 17)
        let base = CGPoint(x: x, y: i == 0 ? 12 : 13.5)
        let h: CGFloat = i.isMultiple(of: 2) ? -7 : 6
        var leaf = Path()
        leaf.move(to: base)
        leaf.addQuadCurve(
          to: CGPoint(x: x - 8, y: base.y + h), control: CGPoint(x: x - 7, y: base.y))
        leaf.addQuadCurve(to: base, control: CGPoint(x: x - 2, y: base.y + h))
        context.fill(leaf, with: .color(XMTheme.brass))
      }
      context.fill(
        Blossom().path(in: CGRect(x: 0, y: 0, width: 12, height: 12)), with: .color(XMTheme.brass))
    }
    .frame(width: 46, height: 21)
    .accessibilityHidden(true)
  }
}
