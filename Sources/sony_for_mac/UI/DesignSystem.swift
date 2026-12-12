import SwiftUI

// MARK: - Visual language

enum XMTheme {
  // Resolve at draw time so an open panel follows macOS appearance changes.
  static func color(light: UInt32, dark: UInt32) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
      let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
      return NSColor(
        srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: 1)
    })
  }

  static let canvas = color(light: 0xF3F2EE, dark: 0x151516)
  static let surface = color(light: 0xFFFEFC, dark: 0x202022)
  static let inset = color(light: 0xF1F0EC, dark: 0x2D2D30)
  static let surfaceHover = color(light: 0xE5E3DD, dark: 0x3B3B3E)
  static let hairline = Color(nsColor: .separatorColor)
  static let hairlineStrong = Color.primary.opacity(0.30)
  static let secondaryText = Color.primary.opacity(0.76)
  static let tertiaryText = Color.primary.opacity(0.64)
  static let accent = color(light: 0xB3450B, dark: 0xFF965D)
  static let onAccent = color(light: 0xFFFFFF, dark: 0x291609)
  static let success = color(light: 0x17684F, dark: 0x83DEBA)
  static let warning = color(light: 0x895308, dark: 0xFFCA75)
}

extension View {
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
    VStack(alignment: .leading, spacing: compact ? 10 : 16) {
      HStack(spacing: 8) {
        Image(systemName: symbol)
          .font(.system(compact ? .body : .title3, weight: .medium))
          .foregroundStyle(XMTheme.accent)
          .frame(width: compact ? 16 : 20)
          .accessibilityHidden(true)

        Text(title)
          .font(compact ? .headline : .title3.weight(.semibold))
          .accessibilityAddTraits(.isHeader)
          .foregroundStyle(.primary)

        Spacer(minLength: 8)
        trailing
      }

      content
    }
    .padding(compact ? 14 : 18)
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
          .font(.callout.weight(.medium))
        Text(subtitle)
          .font(.caption)
          .foregroundStyle(XMTheme.secondaryText)
          .lineLimit(2)
      }

      Spacer(minLength: 10)
      Toggle("", isOn: $isOn)
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(XMTheme.accent)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityRepresentation {
      Toggle("\(title), \(subtitle)", isOn: $isOn)
    }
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
        .foregroundStyle(prominent ? XMTheme.onAccent : Color.primary)
        .background(prominent ? XMTheme.accent : XMTheme.inset, in: Circle())
        .overlay { Circle().fill(Color.primary.opacity(hovered ? 0.12 : 0)) }
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
    .help(label)
    .accessibilityLabel(label)
  }
}
