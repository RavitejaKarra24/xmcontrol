import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private let controller = HeadphoneController()
  private lazy var automation = Automation(controller: controller)
  private var statusController: StatusItemController?

  func applicationDidFinishLaunching(_ notification: Notification) {
    setupMainMenu()
    controller.ensureStarted()
    automation.start()
    statusController = StatusItemController(controller: controller, automation: automation)
  }

  func applicationWillTerminate(_ notification: Notification) {
    automation.stop()
    controller.stop()
  }

  /// A menu bar app keeps running after its dashboard window closes.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    false
  }

  /// `sonyformac://` links, e.g. from Shortcuts' "Open URLs" action.
  func application(_ application: NSApplication, open urls: [URL]) {
    urls.forEach { automation.handle($0) }
  }

  /// Standard menus so ⌘C, ⌘A, ⌘W, ⌘M, and ⌘Q work in the dashboard window.
  private func setupMainMenu() {
    let mainMenu = NSMenu()

    let appMenuItem = NSMenuItem()
    let appMenu = NSMenu()
    appMenu.addItem(
      NSMenuItem(
        title: "Quit sony_for_mac",
        action: #selector(NSApplication.terminate(_:)),
        keyEquivalent: "q"
      ))
    appMenuItem.submenu = appMenu
    mainMenu.addItem(appMenuItem)

    let editMenuItem = NSMenuItem()
    let editMenu = NSMenu(title: "Edit")
    editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
    editMenu.addItem(
      NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
    editMenuItem.submenu = editMenu
    mainMenu.addItem(editMenuItem)

    let windowMenuItem = NSMenuItem()
    let windowMenu = NSMenu(title: "Window")
    windowMenu.addItem(
      NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
    windowMenu.addItem(
      NSMenuItem(
        title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
    windowMenuItem.submenu = windowMenu
    mainMenu.addItem(windowMenuItem)

    NSApp.mainMenu = mainMenu
  }
}

/// Plain AppKit entry point rather than a SwiftUI `App`: SwiftUI opens its
/// first scene at launch, but this menu bar app should show nothing until the
/// status item is clicked. The dashboard opens only from "All controls".
@main
enum SonyForMacMain {
  static func main() {
    MainActor.assumeIsolated {
      let app = NSApplication.shared
      let delegate = AppDelegate()
      app.delegate = delegate
      app.setActivationPolicy(.accessory)
      withExtendedLifetime(delegate) {
        app.run()
      }
    }
  }
}

/// The full dashboard, created on first request and reused afterwards.
@MainActor
final class DashboardWindowController: NSObject {
  private let controller: HeadphoneController
  private let automation: Automation
  private var window: NSWindow?

  init(controller: HeadphoneController, automation: Automation) {
    self.controller = controller
    self.automation = automation
  }

  func show() {
    let window = self.window ?? makeWindow()
    self.window = window
    if window.isMiniaturized { window.deminiaturize(nil) }
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
  }

  private func makeWindow() -> NSWindow {
    let hosting = NSHostingController(
      rootView: MainWindowView()
        .environmentObject(controller)
        .environmentObject(automation))
    hosting.sizingOptions = [.minSize]
    let window = NSWindow(contentViewController: hosting)
    window.title = "Sony for Mac"
    window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
    window.toolbarStyle = .unifiedCompact
    window.appearance = NSAppearance(named: .aqua)
    window.titlebarAppearsTransparent = true
    window.backgroundColor = NSColor(XMTheme.canvas)
    window.isReleasedWhenClosed = false
    window.setContentSize(NSSize(width: 960, height: 820))
    window.center()
    return window
  }
}

/// Native menu bar item: left-click opens the control panel popover,
/// right-click shows a context menu with Reconnect / Quit.
@MainActor
final class StatusItemController: NSObject {
  private let controller: HeadphoneController
  private let popover = NSPopover()
  private let dashboard: DashboardWindowController
  private var statusItem: NSStatusItem?
  private var cancellables: Set<AnyCancellable> = []

  init(controller: HeadphoneController, automation: Automation) {
    self.controller = controller
    self.dashboard = DashboardWindowController(controller: controller, automation: automation)
    super.init()

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    statusItem = item

    if let button = item.button {
      button.image = statusImage()
      button.title = ""
      button.font = .monospacedDigitSystemFont(
        ofSize: NSFont.systemFontSize(for: .small), weight: .medium)
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      button.target = self
      button.action = #selector(statusItemClicked)
    }

    popover.behavior = .transient
    popover.animates = true
    let hosting = NSHostingController(
      rootView: PanelView(openDashboard: { [weak self] in self?.openDashboard() })
        .environmentObject(controller)
        .environmentObject(automation))
    // Let the panel grow with its controls up to the display's available height.
    popover.appearance = NSAppearance(named: .aqua)
    hosting.sizingOptions = [.preferredContentSize]
    popover.contentViewController = hosting

    // Keep the icon and battery text in sync with live state.
    controller.$battery
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.refreshStatusItem() }
      .store(in: &cancellables)
    controller.$conn
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.refreshStatusItem() }
      .store(in: &cancellables)
  }

  // MARK: Interaction

  @objc private func statusItemClicked() {
    // Status bar buttons fire the action for left *and* right clicks;
    // inspect the current event to tell them apart.
    let event = NSApp.currentEvent
    let isSecondaryClick =
      event?.type == .rightMouseUp
      || event?.type == .otherMouseUp
      || (event?.type == .leftMouseUp && event?.modifierFlags.contains(.control) == true)
    if isSecondaryClick {
      showContextMenu()
    } else {
      togglePopover()
    }
  }

  private func togglePopover() {
    guard let button = statusItem?.button else { return }
    if popover.isShown {
      popover.performClose(nil)
    } else {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      popover.contentViewController?.view.window?.makeKey()
    }
  }

  private func openDashboard() {
    popover.performClose(nil)
    dashboard.show()
  }

  private func showContextMenu() {
    guard let button = statusItem?.button else { return }
    if popover.isShown { popover.performClose(nil) }

    let menu = NSMenu()
    let reconnect = NSMenuItem(
      title: "Reconnect",
      action: #selector(reconnectClicked),
      keyEquivalent: ""
    )
    reconnect.target = self
    menu.addItem(reconnect)
    menu.addItem(.separator())
    let quit = NSMenuItem(
      title: "Quit sony_for_mac",
      action: #selector(quitClicked),
      keyEquivalent: "q"
    )
    quit.target = self
    menu.addItem(quit)

    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 5), in: button)
  }

  @objc private func reconnectClicked() {
    controller.reconnect()
  }

  @objc private func quitClicked() {
    NSApp.terminate(nil)
  }

  // MARK: Appearance

  private func refreshStatusItem() {
    guard let button = statusItem?.button else { return }
    button.image = statusImage()
    if case .connected = controller.conn, let battery = controller.battery {
      button.title = "\(battery.percent)%"
    } else {
      button.title = ""
    }
  }

  private func statusImage() -> NSImage? {
    let lowBattery: Bool
    let description: String
    if case .connected = controller.conn, let battery = controller.battery {
      lowBattery = battery.percent <= 20 && battery.charging != .charging
      description = lowBattery
        ? "sony_for_mac, low battery \(battery.percent)%"
        : "sony_for_mac, battery \(battery.percent)%"
    } else {
      lowBattery = false
      description = "sony_for_mac"
    }
    let name: String
    switch controller.conn {
    case .connected:
      name = lowBattery ? "battery.25" : "headphones"
    case .waitingForHeadphones:
      name = "headphones.slash"
    default:
      name = "headphones"
    }
    let image =
      NSImage(systemSymbolName: name, accessibilityDescription: description)
      ?? NSImage(systemSymbolName: "headphones", accessibilityDescription: description)
    image?.size = NSSize(width: 18, height: 18)
    image?.isTemplate = true
    return image
  }
}
