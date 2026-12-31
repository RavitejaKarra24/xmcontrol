import SwiftUI

struct PanelView: View {
  @EnvironmentObject private var controller: HeadphoneController
  var openDashboard: () -> Void = {}
  #if SONY_SNAPSHOTS
    var targetHeight: CGFloat? = nil
  #endif

  var body: some View {
    // Leave room for the popover arrow. A confirmation plus multipoint controls
    // can exceed a small display even though the usual panel fits without scrolling.
    let limit = (NSScreen.main?.visibleFrame.height ?? 760) - 80
    #if SONY_SNAPSHOTS
      let extra: CGFloat = targetHeight == nil ? 0 : 5
      let fixedVertical = targetHeight == nil
    #else
      let fixedVertical = true
    #endif
    VStack(spacing: 0) {
      #if SONY_SNAPSHOTS
        if targetHeight != nil {
          content(extra: extra)
          Spacer(minLength: 0)
          ConnectionFooter(openDashboard: openDashboard)
        } else {
          ViewThatFits(in: .vertical) {
            content(extra: 0)
            ScrollView { content(extra: 0) }.frame(height: limit)
          }
          .frame(maxHeight: limit)
          ConnectionFooter(openDashboard: openDashboard)
        }
      #else
        ViewThatFits(in: .vertical) {
          content(extra: 0)
          ScrollView { content(extra: 0) }.frame(height: limit)
        }
        .frame(maxHeight: limit)
        ConnectionFooter(openDashboard: openDashboard)
      #endif
    }
    .frame(width: 390)
    #if SONY_SNAPSHOTS
      .frame(height: targetHeight)
    #endif
    .fixedSize(horizontal: false, vertical: fixedVertical)
    .xmPaper()
  }

  private func content(extra: CGFloat) -> some View {
    VStack(spacing: 0) {
      StatusHeader(compact: true)
      VStack(spacing: 14 + extra) {
        HeadphoneAlertBanner()
        if controller.isReady {
          AmbientSection(compact: true)
          ProfileSection(compact: true)
          CompactDevicesBar()
          PlaybackControls(compact: true)
        } else {
          ConnectionGuide().padding(.horizontal, 8)
        }
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 16 + extra)
    }
  }
}

struct MainWindowView: View {
  var body: some View {
    VStack(spacing: 0) {
      ScrollView { DashboardContent() }
      ConnectionFooter()
    }
    .xmPaper()
    .frame(minWidth: 820, idealWidth: 960, minHeight: 600, idealHeight: 820)
    .navigationTitle("Sony for Mac")
  }
}

struct DashboardContent: View {
  @EnvironmentObject private var controller: HeadphoneController

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      StatusHeader()
      HeadphoneAlertBanner()
      if !controller.isReady { ConnectionGuide() }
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
}

extension ListeningProfile {
  fileprivate var landscape: Landscape {
    switch self {
    case .focus: .lakeWindow
    case .commute: .grove
    case .aware: .valley
    case .podcast: .afterglow
    }
  }
}

struct ProfileSection: View {
  @EnvironmentObject private var controller: HeadphoneController
  var compact = false

  var body: some View {
    VStack(alignment: .leading, spacing: compact ? 5 : 8) {
      HStack(alignment: .firstTextBaseline) {
        Text(compact ? "Profiles" : "Listening profiles")
          .font(compact ? .system(size: 16, weight: .semibold, design: .serif) : XMTheme.heading)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: 8)
        if compact, let selected = controller.selectedProfile {
          Text(selected.detail)
            .font(.system(.body, design: .serif).italic())
            .foregroundStyle(XMTheme.secondaryText)
        } else if !compact {
          Text(hint)
            .font(.callout)
            .foregroundStyle(XMTheme.secondaryText)
            .multilineTextAlignment(.trailing)
        }
      }
      HStack(alignment: .top, spacing: compact ? 6 : 10) {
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
      .padding(.horizontal, -3)
      if compact { DeviceNotice(text: controller.notice) }
    }
  }

  private var hint: String {
    if !controller.isReady { return "Connect your headphones to apply a profile." }
    if let notice = controller.notice { return notice }
    if let active = controller.selectedProfile {
      return "Click \(active.title) again to restore your settings."
    }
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

  var body: some View {
    if available {
      Button(action: action) { tile }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(
          selected ? "\(profile.summary)\nClick to restore your previous settings" : profile.summary
        )
        .accessibilityLabel(
          selected ? "Turn off \(profile.title)" : "Apply \(profile.title): \(profile.summary)"
        )
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: selected)
    } else {
      tile.accessibilityElement(children: .combine).help(profile.summary)
    }
  }

  private var tile: some View {
    let radius: CGFloat = compact ? 10 : 14
    return VStack(spacing: compact ? 4 : 6) {
      profile.landscape.painting
        .frame(height: compact ? 50 : 108)
        .clipShape(.rect(cornerRadius: radius))
        .padding(3)
        .overlay {
          RoundedRectangle(cornerRadius: radius + 3)
            .strokeBorder(XMTheme.accent.opacity(selected ? 1 : hovered ? 0.55 : 0), lineWidth: 2)
        }
      HStack(spacing: 3) {
        if selected { Image(systemName: "checkmark").font(.caption.bold()) }
        Text(profile.title).lineLimit(1).minimumScaleFactor(0.9)
      }
      .font(
        compact
          ? .body.weight(selected ? .bold : .medium)
          : .system(size: 16, weight: .semibold, design: .serif)
      )
      .foregroundStyle(selected ? XMTheme.accent : XMTheme.ink)
      if !compact {
        Text(profile.detail)
          .font(.callout)
          .foregroundStyle(XMTheme.secondaryText)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity)
    .contentShape(Rectangle())
  }
}
