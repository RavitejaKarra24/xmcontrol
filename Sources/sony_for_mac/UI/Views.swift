import SwiftUI

struct PanelView: View {
  @EnvironmentObject private var controller: HeadphoneController
  var openDashboard: () -> Void = {}

  var body: some View {
    VStack(spacing: 0) {
      StatusHeader(compact: true)
      VStack(alignment: .leading, spacing: 10) {
        HeadphoneAlertBanner()
        if controller.isReady {
          AmbientSection(compact: true)
          ProfileSection(compact: true)
          CompactDevicesBar()
          PlaybackControls(compact: true)
            .padding(12)
            .xmCardSurface()
        } else {
          ConnectionGuide()
            .padding(6)
        }
      }
      .padding(12)
      ConnectionFooter(openDashboard: openDashboard)
    }
    .frame(width: 382)
    .fixedSize(horizontal: false, vertical: true)
    .background(XMTheme.canvas)
    .onAppear { controller.ensureStarted() }
  }
}

struct MainWindowView: View {
  @EnvironmentObject private var controller: HeadphoneController

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          StatusHeader()
            .clipShape(.rect(cornerRadius: 20))
          HeadphoneAlertBanner()
          ProfileSection()
          if controller.isReady {
            HStack(alignment: .top, spacing: 16) {
              VStack(spacing: 16) {
                AmbientSection()
                EQSection()
                AudioSection()
                ControlsSection()
              }
              .frame(maxWidth: .infinity)
              VStack(spacing: 16) {
                ControlCard("Playback", symbol: "music.note") { PlaybackControls() }
                SoundPressureSection()
                ConnectionSection()
                DevicesSection()
                PowerSection()
              }
              .frame(maxWidth: .infinity)
            }
          }
          AutomationSection()
        }
        .padding(22)
        .frame(maxWidth: 1120)
        .frame(maxWidth: .infinity)
      }
      ConnectionFooter()
    }
    .background(XMTheme.canvas)
    .frame(minWidth: 820, idealWidth: 960, minHeight: 600, idealHeight: 820)
    .navigationTitle("Sony for Mac")
    .onAppear { controller.ensureStarted() }
  }
}

struct ProfileSection: View {
  @EnvironmentObject private var controller: HeadphoneController
  var compact = false

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if !compact {
        HStack {
          Text("Listening profiles")
            .font(.title3.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
          Spacer()
          Text(hint)
            .font(.callout)
            .foregroundStyle(XMTheme.secondaryText)
        }
      }
      HStack(spacing: compact ? 7 : 12) {
        ForEach(ListeningProfile.allCases) { profile in
          ProfileTile(
            profile: profile,
            selected: controller.selectedProfile == profile,
            compact: compact,
            available: controller.isReady,
            action: { controller.toggleProfile(profile) }
          )
        }
      }
      if compact, let notice = controller.notice {
        Label(notice, systemImage: "info.circle")
          .font(.caption).foregroundStyle(XMTheme.accent)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private var hint: String {
    if !controller.isReady { return "Connect your headphones to apply a profile." }
    if let notice = controller.notice { return notice }
    if let active = controller.selectedProfile { return "Click \(active.title) again to restore your settings." }
    return "Changes listening mode, EQ and Speak-to-Chat. Volume stays the same."
  }
}

private struct ProfileTile: View {
  let profile: ListeningProfile
  let selected: Bool
  let compact: Bool
  let available: Bool
  let action: () -> Void

  @State private var hovered = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var ink: Color {
    switch profile {
    case .focus: XMTheme.color(light: 0x604490, dark: 0xCCB2FF)
    case .commute: XMTheme.color(light: 0x944012, dark: 0xFFB17B)
    case .aware: XMTheme.color(light: 0x16634B, dark: 0x82DBB2)
    case .podcast: XMTheme.color(light: 0x315D95, dark: 0x95C6FF)
    }
  }

  var body: some View {
    if available {
      Button(action: action) { tile }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(selected ? "\(profile.summary)\nClick to restore your previous settings" : profile.summary)
        .accessibilityLabel(selected ? "Turn off \(profile.title)" : "Apply \(profile.title): \(profile.summary)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: selected)
    } else {
      tile.accessibilityElement(children: .combine).help(profile.summary)
    }
  }

  private var tile: some View {
    VStack(alignment: compact ? .center : .leading, spacing: compact ? 6 : 8) {
      Image(systemName: profile.symbol)
        .font(.system(compact ? .title3 : .title2, weight: .medium))
        .foregroundStyle(ink)
        .frame(height: compact ? 18 : 28)
        .accessibilityHidden(true)
      Text(profile.title)
        .font(compact ? .caption.weight(.semibold) : .headline)
      if !compact {
        Text(profile.detail)
          .font(.callout)
          .foregroundStyle(XMTheme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: 32, alignment: .topLeading)
      }
    }
    .frame(maxWidth: .infinity, alignment: compact ? .center : .leading)
    .padding(compact ? 9 : 15)
    .background(alignment: .topTrailing) {
      if !compact {
        ProfileLines(profile: profile, ink: ink)
          .frame(width: 115, height: 54)
      }
    }
    .background(ink.opacity(selected ? 0.24 : hovered ? 0.16 : 0.085))
    .background(XMTheme.surface)
    .clipShape(.rect(cornerRadius: compact ? 12 : 16))
    .overlay {
      RoundedRectangle(cornerRadius: compact ? 12 : 16)
        .strokeBorder(ink.opacity(selected ? 1 : hovered ? 0.65 : 0.17), lineWidth: selected ? 2 : 1)
    }
    .overlay(alignment: .topTrailing) {
      if selected {
        Image(systemName: "checkmark.circle.fill")
          .font(compact ? .caption : .title3)
          .foregroundStyle(XMTheme.surface, ink)
          .padding(compact ? 5 : 10)
      }
    }
    .contentShape(.rect(cornerRadius: compact ? 12 : 16))
  }
}

/// Different contours for each profile, kept clear of the label and icon.
private struct ProfileLines: View {
  let profile: ListeningProfile
  let ink: Color

  var body: some View {
    Canvas { context, size in
      let fade = GraphicsContext.Shading.linearGradient(
        Gradient(colors: [.clear, ink.opacity(0.58)]), startPoint: .zero,
        endPoint: CGPoint(x: size.width, y: 0))
      for index in 0..<12 {
        let offset = CGFloat(index) * 3.5
        var path = Path()
        path.move(to: CGPoint(x: 0, y: offset + 16))
        switch profile {
        case .focus:
          path.addCurve(to: CGPoint(x: 120, y: offset - 36),
                        control1: CGPoint(x: 76, y: offset + 45), control2: CGPoint(x: 50, y: offset - 36))
        case .commute:
          path.addLine(to: CGPoint(x: 46, y: offset + 16))
          path.addLine(to: CGPoint(x: 88, y: offset - 26))
          path.addLine(to: CGPoint(x: 120, y: offset - 26))
        case .aware:
          path.addCurve(to: CGPoint(x: 120, y: offset - 14),
                        control1: CGPoint(x: 72, y: offset - 62), control2: CGPoint(x: 54, y: offset + 60))
        case .podcast:
          for x in stride(from: 12, through: 120, by: 12) {
            path.addLine(to: CGPoint(x: CGFloat(x), y: x.isMultiple(of: 24) ? offset + 16 : offset - CGFloat(x) / 3))
          }
        }
        context.stroke(path, with: fade, lineWidth: 1)
      }
    }
    .accessibilityHidden(true)
  }
}
