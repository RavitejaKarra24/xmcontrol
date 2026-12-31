import SwiftUI

struct StatusHeader: View {
  @EnvironmentObject private var controller: HeadphoneController
  var compact = false

  private var model: String {
    if case .connected(let name) = controller.conn {
      return controller.model.isEmpty ? name : controller.model
    }
    return "WH-1000XM5"
  }

  private var status: String {
    switch controller.conn {
    case .connected: controller.isReady ? "Connected" : "Syncing settings"
    case .connecting: "Connecting"
    case .failed: "Retrying"
    case .waitingForHeadphones, .idle: "Not connected"
    }
  }

  var body: some View {
    VStack(spacing: 8) {
      if compact {
        illustration.clipShape(OrchardHorizon())
        HStack(spacing: 12) {
          OrchardSprig()
          modelName
          OrchardSprig().scaleEffect(x: -1, y: 1)
        }
        .padding(.horizontal, 18)
        if controller.isReady { metrics.foregroundStyle(XMTheme.secondaryText) }
      } else {
        illustration.clipShape(.rect(cornerRadius: 20))
      }
    }
  }

  private var modelName: some View {
    Text(model)
      .font(.system(size: compact ? 26 : 39, weight: .medium, design: .serif))
      .lineLimit(1)
      .minimumScaleFactor(0.75)
      .accessibilityAddTraits(.isHeader)
  }

  private var illustration: some View {
    Landscape.orchard.painting
      .frame(height: compact ? 246 : 286)
      .overlay {
        if compact {
          LinearGradient(
            colors: [.black.opacity(0.58), .clear], startPoint: .top,
            endPoint: UnitPoint(x: 0.5, y: 0.34))
        } else {
          LinearGradient(
            colors: [XMTheme.ink.opacity(0.94), XMTheme.ink.opacity(0.68), .clear],
            startPoint: .leading, endPoint: UnitPoint(x: 0.54, y: 0.5))
        }
      }
      .overlay(alignment: .topLeading) {
        HStack(spacing: 8) {
          Blossom().fill(XMTheme.gold).frame(width: 27, height: 27).accessibilityHidden(true)
          Text("Sony").font(.system(size: 28, weight: .medium, design: .serif))
          if compact {
            Spacer()
            connection
          }
        }
        .padding(.horizontal, compact ? 19 : 30)
        .padding(.top, compact ? 14 : 24)
      }
      .overlay(alignment: .bottomLeading) {
        if !compact {
          VStack(alignment: .leading, spacing: 9) {
            connection
            modelName
            if controller.isReady { metrics }
          }
          .padding(30)
          .frame(maxWidth: 410, alignment: .leading)
        }
      }
      .foregroundStyle(XMTheme.surface)
      .shadow(color: .black.opacity(0.32), radius: 2, y: 1)
      .overlay(alignment: compact ? .bottomLeading : .trailing) {
        HeadphoneArtwork(
          ancMode: controller.anc.mode, isConnected: controller.isReady, compact: compact
        )
        .frame(width: compact ? 166 : 250, height: compact ? 166 : 258)
        .padding(.bottom, compact ? 10 : 0)
        .padding(.trailing, compact ? 0 : 15)
      }
  }

  private var connection: some View {
    HStack(spacing: 6) {
      Image(systemName: controller.isReady ? "checkmark.circle.fill" : "headphones")
        .foregroundStyle(XMTheme.gold).accessibilityHidden(true)
      Text(status).font(.body.weight(.medium))
    }
    .padding(.horizontal, 11).padding(.vertical, 6)
    .background(XMTheme.ink.opacity(0.9), in: Capsule())
    .overlay { Capsule().strokeBorder(XMTheme.canvas.opacity(0.44)) }
  }

  private var metrics: some View {
    HStack(spacing: compact ? 13 : 18) {
      if let battery = controller.battery {
        let symbol =
          battery.charging == .charging
          ? "battery.100.bolt" : "battery.\(Int((Double(battery.percent) / 25).rounded()) * 25)"
        Label("\(battery.percent)%", systemImage: symbol)
          .foregroundStyle(
            battery.percent <= 20 && battery.charging != .charging
              ? (compact ? XMTheme.warning : XMTheme.gold)
              : (compact ? XMTheme.success : XMTheme.surface)
          )
          .accessibilityLabel(
            "Battery \(battery.percent) percent\(battery.charging == .charging ? ", charging" : "")"
          )
      }
      if controller.codec != .unsettled {
        Label(controller.codec.label, systemImage: "waveform")
      }
      if compact, let level = controller.soundPressure.decibels {
        Label("\(level) dB", systemImage: "ear")
          .help("Sound pressure reported by your headphones")
      }
      if !controller.firmware.isEmpty { Text("Firmware \(controller.firmware)") }
    }
    .font((compact ? Font.callout : .body).weight(.medium).monospacedDigit())
    .padding(.horizontal, compact ? 16 : 0)
  }
}

struct ConnectionGuide: View {
  @EnvironmentObject private var controller: HeadphoneController
  @State private var hovered = false

  var body: some View {
    VStack(spacing: 12) {
      if controller.conn.isUp || controller.conn == .connecting {
        HStack {
          ProgressView().controlSize(.small)
          Text(
            controller.conn.isUp
              ? "Reading your headphone settings…" : "Connecting to your headphones…")
        }
      } else {
        if case .failed(let reason) = controller.conn {
          Text("\(reason). Retrying automatically.")
            .foregroundStyle(XMTheme.warning)
        }
        Text("Turn on your headphones and choose them in this Mac’s Bluetooth settings.")
          .font(.body)
          .fixedSize(horizontal: false, vertical: true)
        Button {
          if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
            NSWorkspace.shared.open(url)
          }
        } label: {
          HStack(spacing: 8) {
            Text("Open Bluetooth Settings")
            Image(systemName: "arrow.up.right")
          }
          .font(.callout.weight(.semibold))
          .padding(.horizontal, 14)
          .padding(.vertical, 9)
          .foregroundStyle(XMTheme.onAccent)
          .background(XMTheme.accent, in: Capsule())
          .brightness(hovered ? 0.06 : 0)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        Text("If prompted, allow Bluetooth access in Privacy & Security.")
          .font(.caption)
          .foregroundStyle(XMTheme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
  }
}

// MARK: - Listening mode

struct AmbientSection: View {
  @EnvironmentObject private var controller: HeadphoneController
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var compact = false

  var body: some View {
    ControlCard("Listening mode", symbol: "waveform", compact: compact) {
      HStack(spacing: 2) {
        ForEach(ANCMode.allCases) { mode in
          ListeningModeButton(
            mode: mode,
            selected: controller.anc.mode == mode,
            compact: compact,
            action: { controller.setMode(mode) }
          )
        }
      }
      .padding(3)
      .background(XMTheme.inset, in: Capsule())

      if controller.anc.mode == .ambient {
        if compact {
          HStack(spacing: 8) {
            Image(systemName: "ear.badge.waveform")
              .font(.caption)
              .foregroundStyle(XMTheme.secondaryText)
              .accessibilityHidden(true)
            transparencySlider.controlSize(.small)
            Text("\(controller.anc.ambientLevel)")
              .font(.caption.weight(.semibold).monospacedDigit())
              .foregroundStyle(XMTheme.accent)
              .frame(width: 18, alignment: .trailing)
            Toggle(isOn: voiceFocus) {
              Label("Voice", systemImage: "person.wave.2.fill")
                .font(.caption2.weight(.semibold))
            }
            .toggleStyle(.button)
            .controlSize(.small)
            .help("Focus on Voice: prioritize nearby speech")
          }
          .transition(.opacity)
        } else {
          InsetDivider()
            .transition(.opacity)

          VStack(spacing: 12) {
            HStack {
              Label("Transparency", systemImage: "ear.badge.waveform")
                .font(.callout.weight(.medium))
              Spacer()
              Text("\(controller.anc.ambientLevel)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(XMTheme.accent)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(XMTheme.accent.opacity(0.12), in: Capsule())
            }

            transparencySlider

            FeatureToggleRow(
              symbol: "person.wave.2.fill",
              title: "Focus on Voice",
              subtitle: "Prioritize nearby speech",
              isOn: voiceFocus
            )
          }
          .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
        }
      }
    }
    .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: controller.anc.mode)
  }

  private var transparencySlider: some View {
    Slider(
      value: Binding(
        get: { Double(max(1, min(20, controller.anc.ambientLevel))) },
        set: { controller.setAmbientLevel(Int($0.rounded())) }
      ),
      in: 1...20,
      step: 1
    )
    .tint(XMTheme.accent)
    .accessibilityLabel("Transparency level")
    .accessibilityValue("\(controller.anc.ambientLevel) of 20")
  }

  private var voiceFocus: Binding<Bool> {
    Binding(
      get: { controller.anc.voiceFocus },
      set: { controller.setVoiceFocus($0) }
    )
  }
}

private struct ListeningModeButton: View {
  let mode: ANCMode
  let selected: Bool
  var compact = false
  let action: () -> Void

  @State private var hovered = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        Image(systemName: mode.symbol)
          .foregroundStyle(selected ? XMTheme.gold : XMTheme.secondaryText)
        Text(compact ? mode.shortTitle : mode.title)
          .lineLimit(1)
          .minimumScaleFactor(0.88)
      }
      .font(.body.weight(selected ? .semibold : .medium))
      .foregroundStyle(selected ? XMTheme.onAccent : XMTheme.secondaryText)
      .frame(maxWidth: mode == .off ? 72 : .infinity, minHeight: 36)
      .background(selected ? XMTheme.accent : hovered ? XMTheme.surface : .clear, in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
    .accessibilityLabel(mode.title)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .animation(reduceMotion ? nil : .smooth(duration: 0.18), value: selected)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
  }
}

// MARK: - Equalizer

private enum EQBand: Int, CaseIterable, Identifiable {
  case clearBass
  case hz400
  case khz1
  case khz2Point5
  case khz6Point3
  case khz16

  var id: Self { self }
  var shortLabel: String {
    switch self {
    case .clearBass: return "Bass"
    case .hz400: return "400"
    case .khz1: return "1k"
    case .khz2Point5: return "2.5k"
    case .khz6Point3: return "6.3k"
    case .khz16: return "16k"
    }
  }
  var fullLabel: String { EQState.bandLabels[rawValue] }
}

struct EQSection: View {
  @EnvironmentObject private var controller: HeadphoneController

  private var currentPreset: EQPreset? {
    EQPreset(rawValue: controller.eq.preset)
  }

  var body: some View {
    ControlCard(
      "Equalizer", symbol: "slider.vertical.3",
      trailing: {
        presetMenu
      },
      content: {
        HStack(alignment: .top, spacing: 6) {
          ForEach(EQBand.allCases) { band in
            EQBandControl(band: band)
          }
        }
        .frame(maxWidth: .infinity)
        .help(currentPreset?.isCustomizable == true
          ? "Custom curve · ±10 steps" : "Move any band to create a custom curve")

        HStack {
          Button("Reset to flat") { controller.resetEqualizer() }
          Spacer()
          if controller.savedEQBands != nil {
            Button("Restore saved") { controller.restoreEqualizer() }
          }
          Button("Save curve") { controller.saveEqualizer() }
        }
        .controlSize(.small)
        .buttonStyle(.bordered)
      }
    )
  }

  private var presetMenu: some View {
    Menu {
      ForEach(controller.availableEQPresets) { preset in
        Button {
          controller.selectPreset(preset)
        } label: {
          if currentPreset == preset {
            Label(preset.label, systemImage: "checkmark")
          } else {
            Text(preset.label)
          }
        }
      }
    } label: {
      Text(currentPreset?.label ?? "Preset")
    }
    .menuStyle(.borderlessButton)
    .fixedSize()
    .accessibilityLabel("Equalizer preset")
  }
}

private struct EQBandControl: View {
  @EnvironmentObject private var controller: HeadphoneController
  let band: EQBand

  @State private var hovered = false
  @FocusState private var focused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var wireValue: Int {
    guard controller.eq.bands.indices.contains(band.rawValue) else { return 10 }
    return controller.eq.bands[band.rawValue]
  }

  private var binding: Binding<Double> {
    Binding(
      get: { Double(wireValue) },
      set: { controller.setBand(index: band.rawValue, wireValue: Int($0.rounded())) }
    )
  }

  var body: some View {
    VStack(spacing: 7) {
      Text(dbLabel)
        .font(.callout.weight(.semibold).monospacedDigit())
        .foregroundStyle(wireValue == 10 ? XMTheme.tertiaryText : XMTheme.accent)

      GeometryReader { proxy in
        let height = proxy.size.height
        let width = proxy.size.width
        let normalized = CGFloat(wireValue) / 20
        let knobY = 7 + (height - 14) * (1 - normalized)

        ZStack(alignment: .topLeading) {
          Capsule()
            .fill(hovered ? XMTheme.hairlineStrong : XMTheme.hairline)
            .frame(width: 5, height: height)
            .position(x: width / 2, y: height / 2)

          Rectangle()
            .fill(XMTheme.hairlineStrong)
            .frame(width: 20, height: 1)
            .position(x: width / 2, y: height / 2)

          Capsule()
            .fill(XMTheme.accent)
            .frame(width: 5, height: abs(knobY - height / 2))
            .position(x: width / 2, y: (height / 2 + knobY) / 2)

          Circle()
            .fill(XMTheme.gold)
            .frame(width: hovered ? 16 : 14, height: hovered ? 16 : 14)
            .overlay { Circle().strokeBorder(XMTheme.accent, lineWidth: 2) }
            .position(x: width / 2, y: knobY)
        }
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0)
            .onChanged { value in
              guard height > 14 else { return }
              let normalizedValue = 1 - min(1, max(0, (value.location.y - 7) / (height - 14)))
              controller.setBand(
                index: band.rawValue,
                wireValue: Int((normalizedValue * 20).rounded())
              )
            }
        )
      }
      .frame(height: 100)

      Text(band.shortLabel)
        .font(.caption.weight(.medium))
        .foregroundStyle(XMTheme.secondaryText)
    }
    .frame(maxWidth: .infinity)
    .onHover { hovered = $0 }
    .focusable()
    .focusEffectDisabled()
    .focused($focused)
    .onKeyPress(.upArrow) {
      controller.setBand(index: band.rawValue, wireValue: wireValue + 1)
      return .handled
    }
    .onKeyPress(.downArrow) {
      controller.setBand(index: band.rawValue, wireValue: wireValue - 1)
      return .handled
    }
    .overlay {
      RoundedRectangle(cornerRadius: 8)
        .strokeBorder(focused ? XMTheme.accent : .clear, lineWidth: 2)
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
    .accessibilityRepresentation {
      Slider(value: binding, in: 0...20, step: 1) {
        Text(band.fullLabel)
      }
      .accessibilityValue(dbLabel)
    }
  }

  private var dbLabel: String {
    let db = wireValue - 10
    return db == 0 ? "0" : "\(db > 0 ? "+" : "")\(db)"
  }
}

// MARK: - Smart audio

struct AudioSection: View {
  @EnvironmentObject private var controller: HeadphoneController
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ControlCard("Smart audio", symbol: "sparkles") {
      FeatureToggleRow(
        symbol: "waveform.badge.plus",
        title: "DSEE Extreme",
        subtitle: "Restore detail in compressed audio",
        isOn: Binding(
          get: { controller.dseeOn },
          set: { controller.setDSEE($0) }
        )
      )

      InsetDivider()

      FeatureToggleRow(
        symbol: "person.wave.2",
        title: "Speak-to-Chat",
        subtitle: "Pause playback when you speak",
        isOn: Binding(
          get: { controller.speakToChatOn },
          set: { controller.setSpeakToChat($0) }
        )
      )

      if controller.speakToChatOn {
        VStack(spacing: 9) {
          MenuValueRow("Sensitivity") {
            Menu {
              ForEach(STCSensitivity.allCases) { sensitivity in
                Button {
                  controller.setSpeakToChatDetail(
                    sensitivity: sensitivity,
                    timeout: controller.stcTimeout
                  )
                } label: {
                  if controller.stcSensitivity == sensitivity {
                    Label(sensitivity.label, systemImage: "checkmark")
                  } else {
                    Text(sensitivity.label)
                  }
                }
              }
            } label: {
              Text(controller.stcSensitivity.label)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
          }

          MenuValueRow("Resume delay") {
            Menu {
              ForEach(STCTimeout.allCases) { timeout in
                Button {
                  controller.setSpeakToChatDetail(
                    sensitivity: controller.stcSensitivity,
                    timeout: timeout
                  )
                } label: {
                  if controller.stcTimeout == timeout {
                    Label(timeout.label, systemImage: "checkmark")
                  } else {
                    Text(timeout.label)
                  }
                }
              }
            } label: {
              Text(controller.stcTimeout.label)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
          }
        }
        .padding(.leading, 39)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
      }
    }
    .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: controller.speakToChatOn)
  }
}

// MARK: - Bluetooth priority

struct ConnectionSection: View {
  @EnvironmentObject private var controller: HeadphoneController

  var body: some View {
    ControlCard("Bluetooth priority", symbol: "antenna.radiowaves.left.and.right") {
      HStack(spacing: 8) {
        ConnectionPriorityButton(
          title: "Sound quality",
          subtitle: "Best detail",
          symbol: "waveform",
          selected: controller.qualityPrior,
          action: { controller.setConnectionMode(qualityPrior: true) }
        )
        ConnectionPriorityButton(
          title: "Stable",
          subtitle: "Fewer dropouts",
          symbol: "link",
          selected: !controller.qualityPrior,
          action: { controller.setConnectionMode(qualityPrior: false) }
        )
      }
    }
  }
}

private struct ConnectionPriorityButton: View {
  let title: String
  let subtitle: String
  let symbol: String
  let selected: Bool
  let action: () -> Void

  @State private var hovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: selected ? "checkmark.circle.fill" : symbol)
          .font(.system(.body, weight: .semibold))
          .foregroundStyle(selected ? XMTheme.accent : XMTheme.secondaryText)
        VStack(alignment: .leading, spacing: 1) {
          Text(title).font(.callout.weight(.semibold))
          Text(subtitle).font(.caption).foregroundStyle(XMTheme.secondaryText)
        }
        Spacer(minLength: 0)
      }
      .padding(9)
      .frame(maxWidth: .infinity)
      .background(
        selected ? XMTheme.accent.opacity(0.11) : (hovered ? XMTheme.surfaceHover : XMTheme.inset),
        in: .rect(cornerRadius: 10)
      )
      .overlay {
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(selected ? XMTheme.accent.opacity(0.55) : XMTheme.hairline, lineWidth: 0.75)
      }
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

// MARK: - Playback

struct PlaybackControls: View {
  @EnvironmentObject private var controller: HeadphoneController
  var compact = false

  var body: some View {
    let layout = compact ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 14))
    layout {
      HStack(spacing: compact ? 5 : 12) {
        IconActionButton(symbol: "backward.end.fill", label: "Previous track", size: compact ? 30 : 36) {
          controller.playback(.trackDown)
        }
        IconActionButton(symbol: "play.fill", label: "Play", prominent: true, size: compact ? 30 : 40) {
          controller.playback(.play)
        }
        IconActionButton(symbol: "pause.fill", label: "Pause", size: compact ? 30 : 40) {
          controller.playback(.pause)
        }
        IconActionButton(symbol: "forward.end.fill", label: "Next track", size: compact ? 30 : 36) {
          controller.playback(.trackUp)
        }
      }

      HStack(spacing: 8) {
        Image(systemName: "speaker.wave.2.fill")
          .font(.caption)
          .foregroundStyle(XMTheme.secondaryText)
          .accessibilityHidden(true)
        Slider(
          value: Binding(
            get: { Double(controller.volume) },
            set: { controller.setVolume(Int($0.rounded())) }
          ),
          in: 0...30,
          step: 1
        )
        .controlSize(compact ? .small : .regular)
        .tint(XMTheme.accent)
        .accessibilityLabel("Headphone volume")
        .accessibilityValue("\(controller.volume) of 30")
        Text("\(controller.volume)")
          .font(.callout.weight(.semibold).monospacedDigit())
          .frame(width: 20, alignment: .trailing)
      }
    }
  }
}

// MARK: - Device settings

struct PowerSection: View {
  @EnvironmentObject private var controller: HeadphoneController

  @State private var confirmingPowerOff = false

  var body: some View {
    ControlCard("Power", symbol: "power") {
      MenuValueRow("Auto power-off") {
        Menu {
          ForEach(AutoPowerOffSetting.allCases) { setting in
            Button {
              controller.setAutoPowerOff(setting)
            } label: {
              if controller.autoPowerOff == setting {
                Label(setting.label, systemImage: "checkmark")
              } else {
                Text(setting.label)
              }
            }
          }
        } label: {
          Text(controller.autoPowerOff.label)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
      }

      InsetDivider()

      Button(role: .destructive) {
        confirmingPowerOff = true
      } label: {
        Label("Power off headphones", systemImage: "power")
          .font(.callout.weight(.medium))
          .foregroundStyle(XMTheme.warning)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 8)
          .background(XMTheme.warning.opacity(0.07), in: .rect(cornerRadius: 10))
          .overlay {
            RoundedRectangle(cornerRadius: 10)
              .strokeBorder(XMTheme.warning.opacity(0.22), lineWidth: 0.75)
          }
      }
      .buttonStyle(.plain)
      .confirmationDialog("Power off your headphones?", isPresented: $confirmingPowerOff) {
        Button("Power off", role: .destructive) { controller.powerOff() }
        Button("Cancel", role: .cancel) { }
      } message: {
        Text("Playback will stop. Turn the headphones on again using their power button.")
      }
    }
  }
}

// MARK: - Footer

struct ConnectionFooter: View {
  @EnvironmentObject private var controller: HeadphoneController
  var openDashboard: (() -> Void)?

  var body: some View {
    HStack(spacing: 14) {
      if let openDashboard {
        Button(action: openDashboard) {
          Label("All controls", systemImage: "arrow.up.right.square")
            .fontWeight(.semibold)
            .foregroundStyle(XMTheme.accent)
        }
        .help("Open the full headphone dashboard")
      } else {
        Label("Direct Bluetooth · No account, cloud or analytics", systemImage: "lock.shield")
          .font(.caption)
      }
      Spacer(minLength: 8)
      Button { controller.reconnect() } label: {
        Label("Reconnect", systemImage: "arrow.clockwise")
      }
      .help("Reconnect headphones")
      .disabled(controller.conn == .connecting)
      Rectangle().fill(XMTheme.hairlineStrong).frame(width: 1, height: 12)
      Button { NSApp.terminate(nil) } label: {
        Label("Quit", systemImage: "power")
      }
      .keyboardShortcut("q", modifiers: .command)
    }
    .buttonStyle(.borderless)
    .font(.callout.weight(.medium))
    .foregroundStyle(XMTheme.secondaryText)
    .padding(.horizontal, openDashboard == nil ? 22 : 20)
    .padding(.vertical, 13)
    .background(XMTheme.surface)
    .overlay(alignment: .top) { InsetDivider() }
  }
}
