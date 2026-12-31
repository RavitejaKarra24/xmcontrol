import SwiftUI

// MARK: - Visual language

enum XMTheme {
  private static func color(_ rgb: UInt32) -> Color {
    Color(
      .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }

  static let canvas = color(0xFBF6E9)
  static let surface = color(0xFFFCF5)
  static let inset = color(0xEAE9D9)
  static let surfaceHover = color(0xDFE4CE)
  static let hairline = color(0xDDD9C6)
  static let hairlineStrong = color(0x86988A)
  static let ink = color(0x143D34)
  static let secondaryText = color(0x3F5A50)
  static let tertiaryText = color(0x58665A)
  static let accent = color(0x195346)
  static let onAccent = surface
  static let success = color(0x17684F)
  static let warning = color(0x943C1B)
  static let gold = color(0xFFCF70)
  static let brass = color(0xAE7329)
  static let heading = Font.system(.title2, design: .serif, weight: .semibold)
}

extension View {
  func xmPaper() -> some View {
    background(XMTheme.canvas)
      .foregroundStyle(XMTheme.ink)
      .tint(XMTheme.accent)
      .environment(\.colorScheme, .light)
  }

  func xmCardSurface() -> some View {
    background(XMTheme.surface, in: .rect(cornerRadius: 16))
      .overlay {
        RoundedRectangle(cornerRadius: 16).strokeBorder(XMTheme.hairline, lineWidth: 0.75)
          .allowsHitTesting(false)
      }
  }
}

struct ControlCard<Content: View, Trailing: View>: View {
  let title: String
  let symbol: String
  var compact = false
  @ViewBuilder let trailing: Trailing
  @ViewBuilder let content: Content

  init(
    _ title: String,
    symbol: String,
    compact: Bool = false,
    @ViewBuilder trailing: () -> Trailing,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.symbol = symbol
    self.compact = compact
    self.trailing = trailing()
    self.content = content()
  }

  var body: some View {
    if compact {
      VStack(spacing: 10) {
        trailing
        content
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel(title)
    } else {
      card
    }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 8) {
        Image(systemName: symbol)
          .font(.system(.title3, weight: .medium))
          .foregroundStyle(XMTheme.brass)
          .frame(width: 20)
          .accessibilityHidden(true)

        Text(title)
          .font(XMTheme.heading)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)
        trailing
      }

      content
    }
    .padding(18)
    .xmCardSurface()
  }
}

extension ControlCard where Trailing == EmptyView {
  init(
    _ title: String,
    symbol: String,
    compact: Bool = false,
    @ViewBuilder content: () -> Content
  ) {
    self.init(title, symbol: symbol, compact: compact, trailing: { EmptyView() }, content: content)
  }
}

struct FeatureToggleRow: View {
  let symbol: String
  let title: String
  let subtitle: String
  @Binding var isOn: Bool

  var body: some View {
    HStack(spacing: 11) {
      Image(systemName: symbol)
        .font(.system(.body, weight: .medium))
        .foregroundStyle(isOn ? XMTheme.accent : XMTheme.secondaryText)
        .frame(width: 28, height: 28)
        .background(
          isOn ? XMTheme.accent.opacity(0.12) : XMTheme.inset,
          in: .rect(cornerRadius: 8)
        )
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.body.weight(.medium))
        Text(subtitle)
          .font(.callout)
          .foregroundStyle(XMTheme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }

      Spacer(minLength: 10)
      Toggle(title, isOn: $isOn)
        .toggleStyle(OrchardSwitch())
    }
    .accessibilityElement(children: .ignore)
    .accessibilityRepresentation {
      Toggle("\(title), \(subtitle)", isOn: $isOn)
    }
  }
}

private struct OrchardSwitch: ToggleStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovered = false

  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      Capsule()
        .fill(configuration.isOn ? XMTheme.accent : XMTheme.tertiaryText)
        .overlay(alignment: configuration.isOn ? .trailing : .leading) {
          Circle().fill(configuration.isOn ? XMTheme.gold : XMTheme.surface).padding(3)
        }
        .frame(width: 38, height: 22)
        .frame(height: 26)
        .contentShape(Rectangle())
        .brightness(hovered ? 0.08 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isOn)
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
  }
}

struct InsetDivider: View {
  var body: some View {
    Rectangle()
      .fill(XMTheme.hairline)
      .frame(height: 1)
  }
}

struct MenuValueRow<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  init(_ title: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    HStack {
      Text(title)
        .font(.callout)
        .foregroundStyle(XMTheme.secondaryText)
      Spacer(minLength: 12)
      content
    }
  }
}

struct IconActionButton: View {
  let symbol: String
  let label: String
  var prominent = false
  let size: CGFloat
  let action: () -> Void

  @State private var hovered = false

  var body: some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(.callout, weight: .semibold))
        .frame(width: size, height: size)
        .foregroundStyle(prominent ? XMTheme.gold : XMTheme.ink)
        .background(prominent ? XMTheme.accent : XMTheme.inset, in: Circle())
        .overlay {
          Circle().fill((prominent ? XMTheme.gold : XMTheme.accent).opacity(hovered ? 0.18 : 0))
        }
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
    .help(label)
    .accessibilityLabel(label)
  }
}
