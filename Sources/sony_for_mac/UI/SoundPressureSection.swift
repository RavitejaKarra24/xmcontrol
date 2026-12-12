import SwiftUI

struct SoundPressureSection: View {
  @EnvironmentObject private var controller: HeadphoneController

  var body: some View {
    ControlCard("Sound pressure", symbol: "ear.badge.waveform", trailing: {
      if controller.soundPressure.decibels != nil {
        Label("Live", systemImage: "waveform")
          .font(.callout.weight(.medium))
          .foregroundStyle(XMTheme.success)
      }
    }) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(controller.soundPressure.decibels.map(String.init) ?? "—")
          .font(.system(size: 42, weight: .medium, design: .rounded).monospacedDigit())
          .foregroundStyle(XMTheme.accent)
        Text("dB")
          .font(.title3.weight(.medium))
          .foregroundStyle(XMTheme.secondaryText)
        Spacer()
        if controller.soundPressure == .waiting {
          ProgressView().controlSize(.small)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Current sound pressure")
      .accessibilityValue(controller.soundPressure.decibels.map { "\($0) decibels, headphone estimate" } ?? controller.soundPressure.title)

      if let decibels = controller.soundPressure.decibels {
        LevelMeter(decibels: decibels)
      }

      VStack(alignment: .leading, spacing: 5) {
        Text(controller.soundPressure.title)
          .font(.callout.weight(.medium))
        Text(controller.soundPressure.detail)
          .font(.caption)
          .foregroundStyle(XMTheme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      if controller.soundPressure == .unavailable {
        Button("Check again") { controller.retrySoundPressure() }
          .buttonStyle(.borderless)
          .font(.caption)
      }
    }
  }
}

/// A visual scale only. The numeric readout retains levels above the scale.
private struct LevelMeter: View {
  let decibels: Int

  var body: some View {
    VStack(spacing: 6) {
      HStack(alignment: .bottom, spacing: 3) {
        ForEach(0...60, id: \.self) { tick in
          Capsule()
            .fill(tick * 2 <= decibels ? XMTheme.accent : XMTheme.hairline)
            .frame(height: tick.isMultiple(of: 15) ? 28 : 20)
        }
      }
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
