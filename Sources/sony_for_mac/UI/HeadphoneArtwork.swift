import SwiftUI

/// Scalable illustration shared by the dashboard and menu bar. All coordinates
/// are in a 240-point square so the hardware details stay aligned as it scales.
struct HeadphoneArtwork: View {
  var body: some View {
    Canvas { context, size in
      let scale = min(size.width * 0.72, size.height * 0.89) / 240
      guard scale > 0 else { return }
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.scaleBy(x: scale, y: scale)
      let outerRadius = size.width / (2 * scale)
      for radius in stride(from: 88, through: Int(outerRadius), by: 8) {
        let r = CGFloat(radius)
        context.stroke(
          Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)),
          with: .color(.orange.opacity(0.42 * (1 - r / outerRadius))), lineWidth: 1)
      }
      context.fill(
        Path(ellipseIn: CGRect(x: -80, y: -80, width: 160, height: 160)),
        with: .linearGradient(
          Gradient(colors: [Color(red: 1, green: 0.61, blue: 0.32), Color(red: 0.84, green: 0.29, blue: 0.11)]),
          startPoint: CGPoint(x: -60, y: -60), endPoint: CGPoint(x: 35, y: 80)))

      context.rotate(by: .degrees(17))
      context.translateBy(x: -120, y: -118)
      context.addFilter(.shadow(color: .black.opacity(0.32), radius: 6, x: 1, y: 6))
      context.drawLayer { layer in
        drawBand(in: &layer)
        drawCup(in: layer, front: false)
        drawCup(in: layer, front: true)
      }
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }

  private func drawBand(in context: inout GraphicsContext) {
    var arch = Path()
    arch.move(to: CGPoint(x: 39, y: 142))
    arch.addCurve(
      to: CGPoint(x: 122, y: 18), control1: CGPoint(x: 23, y: 65),
      control2: CGPoint(x: 65, y: 18))
    arch.addCurve(
      to: CGPoint(x: 201, y: 142), control1: CGPoint(x: 178, y: 18),
      control2: CGPoint(x: 215, y: 65))
    let ivory = Color(red: 0.94, green: 0.91, blue: 0.86)
    let taupe = Color(red: 0.57, green: 0.52, blue: 0.45)
    let shading = GraphicsContext.Shading.linearGradient(
      Gradient(colors: [taupe, ivory, .white, ivory, taupe, ivory]),
      startPoint: CGPoint(x: 24, y: 86), endPoint: CGPoint(x: 210, y: 80))
    context.stroke(arch, with: shading, lineWidth: 12)
    let cushion = arch.trimmedPath(from: 0.13, to: 0.87)
    context.translateBy(x: 0, y: 3)
    context.stroke(cushion, with: .color(taupe), lineWidth: 18)
    context.translateBy(x: 0, y: -3)
    context.stroke(cushion, with: shading, lineWidth: 18)
    context.translateBy(x: 0, y: -8)
    context.stroke(cushion, with: .color(.white.opacity(0.46)), lineWidth: 1.5)
    context.translateBy(x: 0, y: 8)
  }

  private func drawCup(in original: GraphicsContext, front: Bool) {
    var context = original
    context.translateBy(x: front ? 171 : 66, y: front ? 165 : 162)
    context.rotate(by: .degrees(front ? 24 : -24))

    func shell(_ rect: CGRect, _ tones: [Double]) {
      let colors = tones.map { Color(red: $0, green: $0 * 0.965, blue: $0 * 0.91) }
      context.fill(
        Path(ellipseIn: rect),
        with: .linearGradient(
          Gradient(colors: colors), startPoint: CGPoint(x: rect.minX, y: rect.minY),
          endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
    }

    if front {
      shell(CGRect(x: -48, y: -52, width: 70, height: 109), [0.92, 0.74, 0.4, 0.72])
      shell(CGRect(x: -31, y: -56, width: 78, height: 111), [0.87, 0.56, 0.78, 0.56])
      shell(CGRect(x: -28, y: -56, width: 77, height: 109), [1, 0.95, 0.78, 0.94])
      shell(CGRect(x: -19, y: -51, width: 67, height: 100), [0.99, 0.93, 0.86, 0.78])
      context.fill(Path(roundedRect: CGRect(x: 11, y: -42, width: 10, height: 2.5), cornerRadius: 1.25),
                   with: .color(.black.opacity(0.62)))
    } else {
      shell(CGRect(x: -43, y: -51, width: 68, height: 103), [0.95, 0.86, 0.56, 0.89])
      shell(CGRect(x: -25, y: -51, width: 66, height: 104), [0.66, 0.41, 0.64])
      shell(CGRect(x: -21, y: -51, width: 68, height: 104), [1, 0.87, 0.67, 0.93])
      shell(CGRect(x: -8, y: -36, width: 47, height: 73), [0.56, 0.22, 0.39, 0.68])
      shell(CGRect(x: 1, y: -31, width: 37, height: 64), [0.24, 0.39, 0.58])
    }
  }
}
