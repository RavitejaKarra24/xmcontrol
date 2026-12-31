import SwiftUI

struct SoundPressureSection: View {
  @EnvironmentObject private var controller: HeadphoneController

  var body: some View {
    ControlCard(
      "Sound pressure", symbol: "ear.badge.waveform",
      trailing: {
        if controller.soundPressure.decibels != nil {
          Label("Live", systemImage: "waveform")
            .font(.callout.weight(.medium))
            .foregroundStyle(XMTheme.success)
        }
      },
      content: {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(controller.soundPressure.decibels.map(String.init) ?? "—")
            .font(.system(size: 42, weight: .medium, design: .serif).monospacedDigit())
            .foregroundStyle(XMTheme.accent)
          Text("dB")
            .font(XMTheme.heading)
            .foregroundStyle(XMTheme.secondaryText)
          Spacer()
          if controller.soundPressure == .waiting {
            ProgressView().controlSize(.small)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Current sound pressure")
        .accessibilityValue(
          controller.soundPressure.decibels.map { "\($0) decibels, headphone estimate" }
            ?? controller.soundPressure.title)

        if let decibels = controller.soundPressure.decibels {
          LevelMeter(decibels: decibels)
        }

        VStack(alignment: .leading, spacing: 5) {
          Text(controller.soundPressure.title)
            .font(.callout.weight(.medium))
          Text(controller.soundPressure.detail)
            .font(.callout)
            .foregroundStyle(XMTheme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
        if controller.soundPressure == .unavailable {
          Button("Check again") { controller.retrySoundPressure() }
            .buttonStyle(.borderless)
            .font(.caption)
        }
      })
  }
}

/// A visual scale only. The numeric readout retains levels above the scale.
private struct LevelMeter: View {
  let decibels: Int

  var body: some View {
    VStack(spacing: 6) {
      Canvas { context, size in
        let x = size.width * CGFloat(min(120, decibels)) / 120
        for tick in 0...60 {
          let position = size.width * CGFloat(tick) / 60
          let length: CGFloat = tick.isMultiple(of: 15) ? 13 : tick.isMultiple(of: 5) ? 9 : 5
          let mark = CGRect(x: position - 1, y: size.height - length, width: 2, height: length)
          context.fill(
            Path(roundedRect: mark, cornerRadius: 1),
            with: .color(position <= x ? XMTheme.accent : XMTheme.hairlineStrong))
        }
        let rail = CGRect(x: 0, y: 5, width: size.width, height: 3)
        context.fill(Path(rail), with: .color(XMTheme.hairline))
        context.fill(Path(CGRect(x: 0, y: 5, width: x, height: 3)), with: .color(XMTheme.accent))
        // A pointer rather than a slider thumb: this is a reading, not an adjustment.
        var pointer = Path()
        pointer.move(to: CGPoint(x: x - 6, y: 1))
        pointer.addLine(to: CGPoint(x: x + 6, y: 1))
        pointer.addLine(to: CGPoint(x: x, y: 13))
        pointer.closeSubpath()
        context.fill(pointer, with: .color(XMTheme.gold))
        context.stroke(pointer, with: .color(XMTheme.ink), lineWidth: 1.5)
      }
      .frame(height: 30)
      HStack(spacing: 0) {
        ForEach(0..<4) { index in
          Color.clear.frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
              Text("\(index * 30)").offset(x: index == 0 ? 0 : -7)
            }
        }
      }
      .frame(height: 14)
      .overlay(alignment: .trailing) { Text("120+") }
      .font(.caption.monospacedDigit())
      .foregroundStyle(XMTheme.secondaryText)
    }
    .accessibilityHidden(true)
  }
}
