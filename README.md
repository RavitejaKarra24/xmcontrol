# sony_for_mac

A native macOS menu bar companion for the **Sony WH-1000XM5**, built with Swift and SwiftUI.

Control noise cancelling, transparency, equalizer, live sound pressure, multipoint devices, playback, and headphone settings over direct Bluetooth — no Sony account, cloud, analytics, Electron, or third-party dependencies.

### Menu bar quick panel

<table align="center">
  <tr>
    <th align="center">Noise cancelling · Silver</th>
    <th align="center">Transparency · Midnight Blue</th>
  </tr>
  <tr>
    <td align="center" valign="top">
      <img src="Docs/orchard-panel.png" width="340" alt="Sony menu bar panel in Noise Cancelling mode with Silver WH-1000XM5, Commute profile, and multipoint device switcher" />
    </td>
    <td align="center" valign="top">
      <img src="Docs/orchard-panel-transparency.png" width="340" alt="Sony menu bar panel in Transparency mode with Midnight Blue WH-1000XM5, Focus on Voice, and multipoint device switcher" />
    </td>
  </tr>
</table>

### Full dashboard

<p align="center">
  <img src="Docs/orchard-dashboard.png" width="740" alt="Sony for Mac full dashboard showing listening profiles, transparency, 6-band equalizer, live sound pressure meter, Bluetooth priority, Smart Audio, multipoint devices, headphone controls, power, and automation" />
</p>

## Install and run

Requires **macOS 14 or later** and Apple's Command Line Tools:

```sh
xcode-select --install
./Scripts/run.sh
```

Or install into `~/Applications`:

```sh
./install.sh
```

Allow Bluetooth access when macOS asks and connect your WH-1000XM5 in Bluetooth Settings. Click the headphones menu bar icon for quick controls, or right-click it for Reconnect and Quit.

Use `INSTALL_DIR=/Applications ./install.sh` to choose another folder, or `OPEN_APP=0 ./install.sh` to install without launching. Add the app to Login Items in System Settings to start at login.

This app was previously named XMControl. The installer quits and replaces an `XMControl.app` in the same folder, and a saved EQ curve carries over on first launch. Build products are ad-hoc signed with hardened runtime for local use (not Developer ID signed or notarized).

## Profiles

| Profile | Listening mode | EQ | Speak-to-Chat |
| --- | --- | --- | --- |
| Focus | Noise cancelling | Flat and balanced | Off |
| Commute | Noise cancelling | Gentle bass lift | Off |
| Aware | Transparency, level 20 | Flat and balanced | Off |
| Podcast | Noise cancelling | Reduced bass, clearer mids | Off |

App-authored starting points using six-band custom EQ. Volume, DSEE, Bluetooth priority, and power preferences stay unchanged.

<details>
<summary><strong>Full feature breakdown</strong></summary>

- **Live sound pressure:** a headphone-reported dB estimate, refreshed about every
  two seconds, with explicit unavailable and stale states. Available in the quick
  panel and dashboard. Enable Safe Listening in Sony Sound Connect if needed.
  Verified with live XM5 firmware 2.5.1 replies. Read the
  [sound-level investigation](sound_level.md) for protocol details and model support.
- **Quick panel:** listening profiles, ambient sound, and playback from the menu
  bar, with an **All controls** shortcut to the full dashboard. When another
  device is connected too, a **Switch** control appears.
- **Listening mode:** noise cancelling, transparency (1–20), and off, with Focus
  on Voice in transparency mode.
- **Equalizer:** Sony preset selection and six custom bands: Clear Bass, 400 Hz,
  1 kHz, 2.5 kHz, 6.3 kHz, and 16 kHz. Reset to flat or save/restore one personal
  curve on this Mac. Use Up/Down arrow keys on a focused band for precise edits.
- **Smart audio:** DSEE Extreme; Speak-to-Chat, sensitivity, and resume delay.
- **Connection:** sound quality or connection stability priority, and the active
  codec.
- **Headphone controls:** touch panel on/off (Siri is restored when it comes
  back on), the NC/AMB button's cycle, pause when taken off, and voice guidance.
- **Devices (multipoint):** connect to two devices, switch automatically to the
  device that starts playing, and the paired-device list. Play from, connect,
  disconnect, or forget each device, and put the headphones in pairing mode.
  This Mac is marked and can't be disconnected from here.
- **Confirmations:** cautions the headphones raise (for example before
  reconnecting) appear as a Continue/Cancel banner.
- **Automation:** apply a profile while a chosen app is in front, global
  shortcuts (⌃⌥⌘N next mode, ⌃⌥⌘1–4 profiles), and `sonyformac://` links for
  Shortcuts. Shortcuts are off by default and need no extra permissions.
- **Playback:** volume (0–30), play, pause, and track skip.
- **Device:** battery and firmware, wear-based auto power-off, and a confirmed
  power-off action. Reconnects automatically when the headphones become available.
- **Accessibility:** labeled controls, visible EQ keyboard focus, improved text
  contrast, and reduced-motion-aware animations.

Controls become available after the initial headphone settings sync. Changes
are sent immediately (sliders are debounced); profiles and EQ selections request
fresh state afterward. Multi-setting profiles are not atomic: a disconnect can
interrupt application. Reconnect and apply again if necessary.

</details>

## Development and tests

```sh
swift build
./Scripts/test.sh                 # works with Command Line Tools alone
swift test                        # alternative: requires full Xcode / XCTest
./Scripts/package_app.sh release  # build, package, sign, and verify
./Scripts/make_icon.sh            # regenerate AppIcon.icns (needs librsvg)
./Scripts/snapshots.sh            # offscreen UI renders in /tmp/sony-*.png
```

The snapshot executable uses sample readings and paired devices. It excludes the
app delegate and cannot start Bluetooth.

`Resources/Art/` contains the orchard and four profile prints adapted from Sfera.
The icon combines `Resources/AppIcon.svg` and `Resources/Art/near.jpg`; the
prebuilt `Resources/AppIcon.icns` keeps librsvg optional.

The regression suite covers every frame split, all escaped byte values, corrupt
and oversized input, deterministic random streams, payload validation, preset
wire layouts, saved preference validation, disconnected action guards, sound-pressure
capabilities, reply validation, polling, and stale data handling, captured
device-control and multipoint replies, alert handling, and URL commands. CI
runs the tests and packaging on macOS. Live Bluetooth behavior still requires
headphones; software tests are not a hardware compatibility certification.

## Protocol and compatibility

The WH-1000XM5 exposes Sony's Serial HPC V2 service over **classic Bluetooth
RFCOMM**, using service UUID `956C7B26-D49A-4BA8-B03F-B17D393CB6E2`. The app discovers
the RFCOMM channel from the service record; it does not use BLE GATT.

The transport feeds bounded, checked MDR frames into a main-actor controller,
which handles setup and publishes state to SwiftUI. Outgoing commands use the
existing XM5-specific payload layouts in this project.

Only the **WH-1000XM5** is supported. XM6 support has not been implemented or
validated; XM3/XM4 and WF earbuds also need model-specific integration. Renamed headphones are not selected automatically. Multipoint
on/off and device connect/forget actions follow the reference layouts but were
not toggled on hardware; see [Docs/DeviceSettings.md](Docs/DeviceSettings.md).
The Mac must have an active audio link;
a connection only to a phone is not enough. Some factory preset IDs can vary
by firmware; the four app profiles use custom curves instead.

Protocol research references:
[Plutoberth/SonyHeadphonesClient](https://github.com/Plutoberth/SonyHeadphonesClient),
[argjentsahiti/aura-xm5](https://github.com/argjentsahiti/aura-xm5),
[pratikaman/sony-wh1000xm5-mac-control](https://github.com/pratikaman/sony-wh1000xm5-mac-control),
and [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge).

sony_for_mac is an independent project, not affiliated with or endorsed by Sony.

3D headphone model:
["Sony Wh-1000xm5"](https://sketchfab.com/3d-models/sony-wh-1000xm5-5d8aea0a780b49fa89c9c205912414e3)
by [Zalanekee](https://sketchfab.com/Zalanekee), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (converted to SceneKit
`Resources/sony-xm5.scn` with custom PBR finishes).

## Privacy and diagnostics

Raw Bluetooth payloads are never logged. Optional private diagnostics use
Apple's unified logging system and are enabled only for the process launched
with `SONY_FOR_MAC_DIAGNOSTICS=1`. Saved EQ values stay in local macOS preferences.
Read [SECURITY.md](SECURITY.md) for protections, limits, and legacy log handling.
