import Combine
import Foundation
import IOBluetooth

/// Session state machine: owns the link, performs the handshake, keeps the
/// published UI state in sync with the headphones, and exposes actions.
@MainActor
final class HeadphoneController: ObservableObject {
  enum ConnState: Equatable {
    case idle
    case waitingForHeadphones
    case connecting
    case connected(String)
    case failed(String)

    var isUp: Bool {
      if case .connected = self { return true }
      return false
    }

    init(from linkState: SonyLink.State) {
      switch linkState {
      case .idle: self = .idle
      case .waitingForHeadphones: self = .waitingForHeadphones
      case .connecting: self = .connecting
      case .connected(let name): self = .connected(name)
      case .failed(let reason): self = .failed(reason)
      }
    }
  }

  // MARK: Published state

  @Published private(set) var conn: ConnState = .idle
  @Published private(set) var battery: BatteryInfo?
  @Published private(set) var codec: AudioCodec = .unsettled
  @Published private(set) var anc = ANCState()
  @Published private(set) var eq = EQState.flat
  @Published private(set) var availableEQPresets: [EQPreset] = EQPreset.allCases
  @Published private(set) var dseeOn = false
  @Published private(set) var qualityPrior = true
  @Published private(set) var autoPowerOff: AutoPowerOffSetting = .whenRemoved
  @Published private(set) var speakToChatOn = false
  @Published private(set) var stcSensitivity: STCSensitivity = .auto
  @Published private(set) var stcTimeout: STCTimeout = .mid
  @Published private(set) var volume = 15
  @Published private(set) var model = ""
  @Published private(set) var firmware = ""
  @Published private(set) var soundPressure: SoundPressureState = .waiting
  private var soundPressureMonitor = SoundPressureMonitor()
  private var soundPressureTimer: Timer?

  @Published private(set) var isReady = false

  // MARK: Device controls (nil until the headphones report them)

  @Published var pauseWhenRemoved: Bool?
  @Published var ncButtonMode: NCButtonMode?
  @Published var voiceGuidanceOn: Bool?
  @Published var voiceAssistant: VoiceAssistantSetting?
  @Published var touchPanelOn: Bool?
  @Published var multipointOn: Bool?
  @Published var pairedDevices: PairedDeviceList?
  @Published var autoSwitchOn: Bool?
  @Published var pairingModeOn: Bool?
  /// A headphone caution waiting for the user's answer.
  @Published var pendingAlert: HeadphoneAlert?
  var pendingAlertQueue: [HeadphoneAlert] = []
  /// Short feedback for device and multipoint actions.
  @Published var deviceNotice: String?
  var generalSettingSlots: [GeneralSettingKind: UInt8] = [:]
  var preconfirmedAlerts: [UInt8: TimeInterval] = [:]
  var lastUserActionAt: TimeInterval = -.infinity
  var assistantBeforeTouchPanelOff: VoiceAssistantSetting?
  var restoreAssistantWhenTouchPanelOn = false
  private var cachedHostAddress: String?
  /// This Mac's Bluetooth address in the headphones' "AA:BB:…" form.
  /// Never caches nil or an all-zero address so recovery works once Bluetooth is ready.
  var hostAddress: String? {
    get {
      if let cachedHostAddress { return cachedHostAddress }
      guard let raw = IOBluetoothHostController.default()?.addressAsString(),
        let normalized = DeviceCmd.normalizedAddress(raw),
        normalized != "00:00:00:00:00:00"
      else { return nil }
      cachedHostAddress = normalized
      return normalized
    }
    set {
      cachedHostAddress = newValue.flatMap(DeviceCmd.normalizedAddress)
    }
  }
  @Published private(set) var savedEQBands: [Int]? = {
    SavedEqualizer.migrateLegacyCurve()
    return SavedEqualizer.load()
  }()
  @Published private(set) var notice: String?
  private var initialSettings: Set<String> = []

  /// The profile the user explicitly chose, while the headphones still match it.
  /// Settings that merely coincide with a profile never count as selected.
  var selectedProfile: ListeningProfile? {
    guard isReady, let profile = activeProfile,
      profile.matches(anc: anc, eq: eq, speakToChat: speakToChatOn) else { return nil }
    return profile
  }

  @Published private(set) var activeProfile: ListeningProfile?
  /// The user's own settings from before the first profile was applied.
  private var profileRestorePoint: (anc: ANCState, eq: EQState, speakToChat: Bool)?

  // MARK: Session

  private var link: SonyLink?
  private var gotHandshakeReply = false
  private var handshakeTimer: Timer?
  private var pollTimer: Timer?
  /// Debounce tasks for slider drags so we don't flood the control channel.
  private var eqSendTask: Task<Void, Never>?
  private var ambientSendTask: Task<Void, Never>?
  private var volumeSendTask: Task<Void, Never>?

  private var audioDSEEType: UInt8 { 0x01 }
  private var audioConnModeType: UInt8 { 0x00 }

  #if SONY_SNAPSHOTS
    // The offscreen renderer has no app delegate, Bluetooth channel or timers.
    func ensureStarted() { preconditionFailure("Snapshots must not start Bluetooth") }

    func preview(profile: ListeningProfile?, detailed: Bool) {
      hostAddress = "02:00:00:00:00:01"
      conn = .connected("WH-1000XM5")
      firmware = "2.5.1"
      battery = BatteryInfo(percent: 80, charging: .notCharging)
      codec = .aac
      soundPressure = .reading(68)
      activeProfile = profile
      anc = profile?.anc ?? ANCState(mode: .ambient, ambientLevel: 12, voiceFocus: true)
      eq = profile?.eq ?? EQState(bands: [13, 9, 11, 14, 12, 11])
      dseeOn = true
      speakToChatOn = profile == nil
      isReady = true
      if detailed {
        savedEQBands = EQState.flat.bands
        touchPanelOn = true
        pauseWhenRemoved = true
        voiceGuidanceOn = false
        voiceAssistant = .device
        ncButtonMode = .all
        multipointOn = true
        autoSwitchOn = true
        pairingModeOn = false
        pairedDevices = PairedDeviceList(devices: [
          PairedDevice(
            address: "02:00:00:00:00:01", name: "MacBook Air", connectionSlot: 1,
            isPlaybackSource: true),
          PairedDevice(
            address: "02:00:00:00:00:02", name: "iPhone", connectionSlot: 2, isPlaybackSource: false
          ),
        ])
      }
    }
  #else
    func ensureStarted() {
      guard link == nil else { return }
      let link = SonyLink()
      link.onState = { [weak self] state in
        self?.handleLinkState(state)
      }
      link.onFrame = { [weak self] frame in
        self?.handle(frame)
      }
      self.link = link
      link.start()
    }
  #endif

  func stop() {
    link?.stop()
    link = nil
    endSession()
  }

  private func handleLinkState(_ state: SonyLink.State) {
    conn = ConnState(from: state)
    if case .connected = state {
      beginSession()
    } else {
      endSession()
    }
  }

  private func beginSession() {
    gotHandshakeReply = false
    send(Cmd.initHandshake)

    // If the device never answers the hello, tear the channel down and let
    // the link's retry logic reconnect.
    handshakeTimer?.invalidate()
    handshakeTimer = Timer(timeInterval: 4, repeats: false) { [weak self] _ in
      Task { @MainActor in
        guard let self, !self.gotHandshakeReply else { return }
        Log.write("session", "handshake timed out, reconnecting")
        self.link?.retryAfterSessionFailure()
      }
    }
    RunLoop.main.add(handshakeTimer!, forMode: .common)
  }

  private func endSession() {
    handshakeTimer?.invalidate()
    handshakeTimer = nil
    pollTimer?.invalidate()
    pollTimer = nil
    eqSendTask?.cancel()
    eqSendTask = nil
    volumeSendTask?.cancel()
    volumeSendTask = nil
    ambientSendTask?.cancel()
    ambientSendTask = nil
    isReady = false
    initialSettings.removeAll()
    availableEQPresets = EQPreset.allCases
    battery = nil
    codec = .unsettled
    model = ""
    firmware = ""
    notice = nil
    activeProfile = nil
    profileRestorePoint = nil
    gotHandshakeReply = false
    soundPressureTimer?.invalidate()
    soundPressureTimer = nil
    soundPressureMonitor = SoundPressureMonitor()
    soundPressure = .waiting
    resetDeviceControls()
  }

  private func refreshAll() {
    // Request the four settings that gate UI readiness first so startup isn't
    // delayed behind optional capabilities on the ACK-serialized link.
    send(Cmd.getANC)
    send(Cmd.getEQ)
    send(Cmd.getVolume)
    send(Cmd.getSpeakToChat)
    send(Cmd.getBattery)
    send(Cmd.getEQCapability)
    send(Cmd.getCodec)
    send(Cmd.getDSEE)
    send(Cmd.getConnectionMode)
    send(Cmd.getAutoPowerOff)
    send(Cmd.getSpeakToChatDetail)
    send(Cmd.getDeviceInfo(1))  // model name
    send(Cmd.getDeviceInfo(2))  // firmware version
    requestDeviceControls()

    pollTimer?.invalidate()
    let timer = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.send(Cmd.getBattery) }
    }
    pollTimer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  func send(_ payload: [UInt8]) {
    guard conn.isUp, gotHandshakeReply || payload == Cmd.initHandshake else { return }
    link?.send(payload)
  }

  /// MDR V2 table 2: voice guidance, multipoint devices and Safe Listening.
  func sendT2(_ payload: [UInt8]) {
    guard conn.isUp, gotHandshakeReply else { return }
    link?.send(payload, type: Wire.dataMDRNo2)
  }

  func noteUserAction() {
    lastUserActionAt = ProcessInfo.processInfo.systemUptime
  }

  // MARK: Frame dispatch

  private func handle(_ frame: MDRFrame) {
    if frame.type == Wire.dataMDRNo2 {
      guard gotHandshakeReply else { return }
      handleTableTwo(frame.payload)
      guard isReady else { return }
      let hadSupport = soundPressureMonitor.support != nil
      soundPressureMonitor.receive(frame.payload, at: ProcessInfo.processInfo.systemUptime)
      soundPressure = soundPressureMonitor.state
      if soundPressure == .unsupported {
        soundPressureTimer?.invalidate()
        soundPressureTimer = nil
      } else if !hadSupport, case .supported = soundPressureMonitor.support {
        pollSoundPressure()
      }
      return
    }
    guard frame.type == Wire.dataMDR, let op = frame.opcode else { return }

    guard gotHandshakeReply || op == T1Command.connectRetProtocolInfo.rawValue else { return }

    switch op {
    case T1Command.connectRetProtocolInfo.rawValue:
      guard !gotHandshakeReply, frame.payload.count >= 2 else { return }
      gotHandshakeReply = true
      handshakeTimer?.invalidate()
      refreshAll()
      handshakeTimer = Timer(timeInterval: 8, repeats: false) { [weak self] _ in
        Task { @MainActor in
          guard let self, !self.isReady else { return }
          self.link?.retryAfterSessionFailure()
        }
      }
      RunLoop.main.add(handshakeTimer!, forMode: .common)

    case T1Command.powerRetStatus.rawValue,
      T1Command.powerNtfyStatus.rawValue:
      if let b = Cmd.parseBattery(frame.payload) { battery = b }

    case T1Command.ncAsmRetParam.rawValue,
      T1Command.ncAsmNtfyParam.rawValue:
      if frame.subType == T1Ext.ncAsmButton {
        if let mode = DeviceCmd.parseNCButton(frame.payload) { ncButtonMode = mode }
      } else if let s = Cmd.parseANC(frame.payload) {
        if ambientSendTask == nil { anc = s }
        received("anc")
      }

    case T1Command.eqebbRetCapability.rawValue:
      if let presets = Cmd.parseEQCapability(frame.payload) { availableEQPresets = presets }

    case T1Command.eqebbRetParam.rawValue,
      T1Command.eqebbNtfyParam.rawValue:
      if let e = Cmd.parseEQ(frame.payload) {
        if eqSendTask == nil { eq = e }
        received("eq")
      }

    case T1Command.playRetParam.rawValue,
      T1Command.playNtfyParam.rawValue:
      if let v = Cmd.parseVolume(frame.payload) {
        if volumeSendTask == nil { volume = v }
        received("volume")
      }

    case T1Command.audioRetParam.rawValue,
      T1Command.audioNtfyParam.rawValue:
      if frame.subType == audioDSEEType,
        let on = Cmd.parseAudioFlag(frame.payload, subType: audioDSEEType)
      {
        dseeOn = on
      } else if frame.subType == audioConnModeType,
        let quality = Cmd.parseAudioFlag(frame.payload, subType: audioConnModeType)
      {
        // 0 = sound quality prior, 1 = stable connection.
        qualityPrior = !quality
      }

    case T1Command.systemRetParam.rawValue, T1Command.systemNtfyParam.rawValue:
      if frame.subType == 0x0C, let on = Cmd.parseSpeakToChat(frame.payload) {
        speakToChatOn = on
        received("speech")
      } else if let on = DeviceCmd.parsePauseWhenRemoved(frame.payload) {
        pauseWhenRemoved = on
      } else if let assistant = DeviceCmd.parseVoiceAssistant(frame.payload) {
        voiceAssistant = assistant
      }

    case T1Command.systemRetExtParam.rawValue, T1Command.systemNtfyExtParam.rawValue:
      if frame.subType == 0x0C, let detail = Cmd.parseSpeakToChatDetail(frame.payload) {
        stcSensitivity = detail.0
        stcTimeout = detail.1
      }

    case T1Command.powerRetParam.rawValue, T1Command.powerNtfyParam.rawValue:
      if let s = Cmd.parseAutoPowerOff(frame.payload) { autoPowerOff = s }

    case T1Command.connectRetDeviceInfo.rawValue:
      if let s = Cmd.parseDeviceInfoString(frame.payload) {
        if frame.subType == 1 { model = s } else { firmware = s }
      }

    case T1Command.commonRetStatus.rawValue, T1Command.commonNtfyStatus.rawValue:
      if frame.subType == 0x02, frame.payload.count >= 3,
        let c = AudioCodec(rawValue: frame.payload[2])
      {
        codec = c
      }

    case T1Ext.gsRetCapability, T1Ext.gsRetParam, T1Ext.gsNtfyParam, T1Ext.alertNtfyParam:
      handleDeviceControl(frame.payload)

    default:
      Log.write("rx", "unhandled opcode 0x\(String(op, radix: 16))")
    }
  }

  private func received(_ setting: String) {
    initialSettings.insert(setting)
    if initialSettings.isSuperset(of: ["anc", "eq", "volume", "speech"]) {
      let needsMonitoring = !isReady
      isReady = true
      handshakeTimer?.invalidate()
      handshakeTimer = nil
      if needsMonitoring { startSoundPressureMonitoring() }
    }
  }

  private func startSoundPressureMonitoring() {
    soundPressureTimer?.invalidate()
    let timer = Timer(timeInterval: SoundPressureMonitor.pollInterval, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.pollSoundPressure() }
    }
    timer.tolerance = 0.2
    soundPressureTimer = timer
    RunLoop.main.add(timer, forMode: .common)
    pollSoundPressure()
  }

  private func pollSoundPressure() {
    guard isReady, conn.isUp else { return }
    let payload = soundPressureMonitor.nextRequest(at: ProcessInfo.processInfo.systemUptime)
    soundPressure = soundPressureMonitor.state
    if soundPressure == .unsupported {
      soundPressureTimer?.invalidate()
      soundPressureTimer = nil
      return
    }
    if let payload { sendT2(payload) }
  }

  func retrySoundPressure() {
    guard isReady else { return }
    noteUserAction()
    soundPressureMonitor = SoundPressureMonitor()
    soundPressure = .waiting
    startSoundPressureMonitoring()
  }

  /// Clicking the selected profile again turns it off and restores prior settings.
  func toggleProfile(_ profile: ListeningProfile) {
    if selectedProfile == profile {
      clearProfile()
    } else {
      applyProfile(profile)
    }
  }

  func applyProfile(_ profile: ListeningProfile, reason: String? = nil) {
    guard isReady else { return }
    noteUserAction()
    if selectedProfile == nil {
      profileRestorePoint = (anc, eq, speakToChatOn)
    }
    activeProfile = profile
    eqSendTask?.cancel()
    eqSendTask = nil
    ambientSendTask?.cancel()
    ambientSendTask = nil
    anc = profile.anc.mode == .ambient
      ? profile.anc
      : ANCState(mode: profile.anc.mode, ambientLevel: anc.ambientLevel, voiceFocus: anc.voiceFocus)
    eq = profile.eq
    speakToChatOn = false
    send(Cmd.setANC(anc))
    send(Cmd.setEQ(eq))
    send(Cmd.setSpeakToChat(false))
    send(Cmd.getANC)
    send(Cmd.getEQCapability)
    send(Cmd.getEQ)
    send(Cmd.getSpeakToChat)
    notice = reason ?? "\(profile.title) on. Click it again to go back."
  }

  func clearProfile() {
    guard isReady else { return }
    guard selectedProfile != nil else {
      activeProfile = nil
      profileRestorePoint = nil
      return
    }
    noteUserAction()
    activeProfile = nil
    guard let restore = profileRestorePoint else { return }
    profileRestorePoint = nil
    eqSendTask?.cancel()
    eqSendTask = nil
    ambientSendTask?.cancel()
    ambientSendTask = nil
    anc = restore.anc
    eq = restore.eq
    speakToChatOn = restore.speakToChat
    send(Cmd.setANC(anc))
    send(Cmd.setEQ(eq))
    send(Cmd.setSpeakToChat(restore.speakToChat))
    send(Cmd.getANC)
    send(Cmd.getEQCapability)
    send(Cmd.getEQ)
    send(Cmd.getSpeakToChat)
    notice = "Profile off. Your previous settings are back."
  }

  /// A manual change to a profile-controlled setting makes it the user's own again.
  private func releaseProfile() {
    activeProfile = nil
    profileRestorePoint = nil
    notice = nil
  }

  func saveEqualizer() {
    guard isReady, eq.bands.count == 6 else { return }
    let clamped = eq.bands.map { max(0, min(20, $0)) }
    savedEQBands = clamped
    UserDefaults.standard.set(clamped, forKey: SavedEqualizer.key)
    notice = "Your EQ curve is saved on this Mac."
  }

  func restoreEqualizer() {
    guard isReady, let bands = savedEQBands else { return }
    noteUserAction()
    releaseProfile()
    eqSendTask?.cancel()
    eqSendTask = nil
    eq = EQState(preset: EQPreset.custom.rawValue, bands: bands)
    send(Cmd.setEQ(eq))
    send(Cmd.getEQ)
    notice = "Saved EQ requested."
  }

  func resetEqualizer() {
    guard isReady else { return }
    noteUserAction()
    releaseProfile()
    eqSendTask?.cancel()
    eqSendTask = nil
    eq = .flat
    send(Cmd.setEQ(eq))
    send(Cmd.getEQ)
  }

  // MARK: Actions — ambient sound

  func setMode(_ mode: ANCMode) {
    guard isReady else { return }
    noteUserAction()
    if mode != anc.mode { releaseProfile() }
    ambientSendTask?.cancel()
    ambientSendTask = nil
    anc.mode = mode
    send(Cmd.setANC(anc))
  }

  func setAmbientLevel(_ level: Int) {
    guard isReady else { return }
    guard anc.mode == .ambient else { return }
    let level = max(1, min(20, level))
    guard level != anc.ambientLevel else { return }
    noteUserAction()
    releaseProfile()
    anc.ambientLevel = level
    let snapshot = anc
    ambientSendTask?.cancel()
    ambientSendTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(150))
      guard !Task.isCancelled else { return }
      self?.ambientSendTask = nil
      self?.send(Cmd.setANC(snapshot))
    }
  }

  func setVoiceFocus(_ on: Bool) {
    guard isReady else { return }
    guard on != anc.voiceFocus else { return }
    noteUserAction()
    releaseProfile()
    ambientSendTask?.cancel()
    ambientSendTask = nil
    anc.voiceFocus = on
    send(Cmd.setANC(anc))
  }

  // MARK: Actions — equalizer

  func selectPreset(_ preset: EQPreset) {
    guard isReady else { return }
    noteUserAction()
    if preset.rawValue != eq.preset { releaseProfile() }
    eqSendTask?.cancel()
    eqSendTask = nil
    eq.preset = preset.rawValue
    send(Cmd.selectEQPreset(preset.rawValue))
    send(Cmd.getEQ)
  }

  /// Slider drag: keep the active custom slot (or switch to Manual) and debounce the write.
  func setBand(index: Int, wireValue: Int) {
    guard isReady else { return }
    guard eq.bands.indices.contains(index) else { return }
    let wireValue = max(0, min(20, wireValue))
    guard wireValue != eq.bands[index] else { return }
    noteUserAction()
    releaseProfile()
    let targetPreset: UInt8 =
      EQPreset(rawValue: eq.preset)?.isCustomizable == true
      ? eq.preset
      : EQPreset.custom.rawValue
    eq.preset = targetPreset
    eq.bands[index] = wireValue

    let snapshot = eq
    eqSendTask?.cancel()
    eqSendTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(180))
      guard !Task.isCancelled else { return }
      self?.eqSendTask = nil
      self?.send(Cmd.setEQ(snapshot))
    }
  }

  // MARK: Actions — audio & power

  func setDSEE(_ on: Bool) {
    guard isReady else { return }
    noteUserAction()
    dseeOn = on
    send(Cmd.setDSEE(on))
  }

  func setConnectionMode(qualityPrior: Bool) {
    guard isReady else { return }
    noteUserAction()
    self.qualityPrior = qualityPrior
    send(Cmd.setConnectionMode(qualityPrior: qualityPrior))
  }

  func setAutoPowerOff(_ setting: AutoPowerOffSetting) {
    guard isReady else { return }
    noteUserAction()
    autoPowerOff = setting
    send(Cmd.setAutoPowerOff(setting))
  }

  func setSpeakToChat(_ on: Bool) {
    guard isReady else { return }
    noteUserAction()
    releaseProfile()
    speakToChatOn = on
    send(Cmd.setSpeakToChat(on))
  }

  func setSpeakToChatDetail(sensitivity: STCSensitivity, timeout: STCTimeout) {
    guard isReady else { return }
    noteUserAction()
    stcSensitivity = sensitivity
    stcTimeout = timeout
    send(Cmd.setSpeakToChatDetail(sensitivity: sensitivity, timeout: timeout))
  }

  /// Slider drag: debounce like the EQ.
  func setVolume(_ level: Int) {
    guard isReady else { return }
    let clamped = max(0, min(30, level))
    guard clamped != volume else { return }
    noteUserAction()
    volume = clamped
    volumeSendTask?.cancel()
    volumeSendTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(120))
      guard !Task.isCancelled else { return }
      self?.volumeSendTask = nil
      self?.send(Cmd.setVolume(clamped))
    }
  }

  func playback(_ control: PlaybackControl) {
    guard isReady else { return }
    noteUserAction()
    send(Cmd.playbackControl(control))
  }

  func powerOff() {
    guard isReady else { return }
    noteUserAction()
    send(Cmd.powerOff)
  }

  func reconnect() {
    if let link {
      link.reconnect()
    } else {
      ensureStarted()
    }
  }
}
