import Combine
import CoreAudio
import Foundation
import IOBluetooth

// All IOBluetooth opens occur on the main run loop. Copy callback buffers
// immediately, then serialize state changes on that same loop.
final class BudsDriver: NSObject, ObservableObject, IOBluetoothRFCOMMChannelDelegate {
  enum Phase: String {
    case offline = "Disconnected"
    case opening = "Connecting"
    case ready = "Connected"
  }
  @Published private(set) var phase: Phase = .offline
  @Published private(set) var state = BudsState()
  @Published private(set) var name = "Galaxy Buds4 Pro"
  @Published private(set) var pending: Setting?
  @Published private(set) var notice = ""
  @Published private(set) var eqReport = ""
  private var checkingGains: [Int]?
  private var presetConfirmed = false
  var available: Bool { phase == .ready && pending == nil }
  private var target: UInt8 = 0
  private var ticket = 0
  private var generation = 0
  private var stream = PacketStream()
  private var channel: IOBluetoothRFCOMMChannel?
  private var device: IOBluetoothDevice?
  private var timer: Timer?
  private var retry = true

  @Published private(set) var routing = false
  @Published private(set) var routeMessage = ""
  private var monitor: Timer?
  private var angleFeed: AnyCancellable?
  func spatialOutput(_ enabled: Bool) {
    monitor?.invalidate()
    monitor = nil
    angleFeed = nil
    routeStop()
    routing = false
    routeMessage = ""
    if enabled && phase == .ready {
      let rc = name.withCString { routeStart($0) }
      if rc != 0 {
        routeMessage =
          rc == -1
          ? "Connect the stereo Buds output and close microphone apps."
          : "Audio unavailable (\(rc)). Check System Audio Recording permission."
      } else {
        routing = true
        routeMessage = "Starting Mac audio…"
        angleFeed = motion.$yaw.sink { routeTurn($0 ?? 0) }
        var previous: Int32 = 0
        monitor = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
          guard let self else { return }
          let n = routeFrames()
          if n == previous {
            self.spatialOutput(false)
            self.routeMessage = "Stream stopped. Check audio permission and the stereo output."
            return
          }
          previous = n
          let label = routeSignal() == 0 ? "Listening for Mac audio" : "Streaming to Buds"
          self.routeMessage = label + (self.motion.yaw == nil ? " · Fixed" : " · Head tracked")
        }
      }
    }
    syncSensor()
  }

  let motion = Motion()
  private var heartbeat: Timer?
  private var listening = false
  func listen(_ enable: Bool) {
    listening = enable
    syncSensor()
  }
  private func syncSensor() {
    let desired = (listening || routing) && (state.values[.spatial] ?? 0) == 3 && phase == .ready
    if !desired {
      if heartbeat != nil { _ = write(Packet(195, [1])) }
      heartbeat?.invalidate()
      heartbeat = nil
      motion.reset()
    } else if heartbeat == nil && write(Packet(195, [0])) {
      heartbeat = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
        self?.motion.expire()
        _ = self?.write(Packet(195, [4]))
      }
    }
  }

  func start() {
    guard timer == nil else { return }
    timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
      guard let self else { return }
      if self.phase == .ready && self.channel?.isOpen() != true {
        self.end("Control connection lost.")
      }
      if self.phase == .offline && self.retry { self.connect(manual: false) }
    }
    connect(manual: false)
  }

  private func end(_ message: String) {
    checkingGains = nil
    eqReport = ""
    listen(false)
    if routing { spatialOutput(false) }
    generation += 1
    ticket += 1
    let old = channel
    channel = nil
    old?.setDelegate(nil)
    old?.close()
    device = nil
    state = BudsState()
    stream = PacketStream()
    pending = nil
    phase = .offline
    notice = message
  }

  // isConnected() can be false even while the Bluetooth audio device is live.
  // Avoid waking a headset in use on another computer during automatic retries.
  private func audioNames() -> Set<String> {
    var a = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDevices,
      mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    let system = AudioObjectID(kAudioObjectSystemObject)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else {
      return []
    }
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / 4)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
    a.mSelector = kAudioObjectPropertyName
    return Set(
      ids.compactMap { id -> String? in
        var value: Unmanaged<CFString>?
        var length = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &length, &value) == noErr else {
          return nil
        }
        return value?.takeRetainedValue() as String?
      })
  }

  func connect(manual: Bool = true) {
    guard phase != .opening, pending == nil else { return }
    let reconnecting = channel != nil
    end("")
    if reconnecting {
      phase = .opening
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
        self?.phase = .offline
        self?.connect(manual: manual)
      }
      return
    }
    retry = true
    let names = audioNames()
    let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter {
      ($0.name ?? "").lowercased().filter { !$0.isWhitespace }.contains("buds4pro")
    }
    guard
      let d = paired.first(where: { names.contains($0.name ?? "") || $0.isConnected() })
        ?? (manual ? paired.first : nil)
    else {
      notice = "Connect Buds4 Pro in Bluetooth settings."
      return
    }
    name = d.name ?? "Galaxy Buds4 Pro"
    let uuid = IOBluetoothSDPUUID(
      data: Data([
        0x2e, 0x73, 0xa4, 0xad, 0x33, 0x2d, 0x41, 0xfc, 0x90, 0xe2, 0x16, 0xbe, 0xf0, 0x65, 0x23,
        0xf2,
      ]))
    var cid: UInt8 = 0
    guard let record = d.getServiceRecord(for: uuid), record.getRFCOMMChannelID(&cid) == 0, cid > 0
    else {
      end("Control service missing. Reconnect in Bluetooth settings.")
      return
    }
    phase = .opening
    device = d
    var opened: IOBluetoothRFCOMMChannel?
    _ = d.openRFCOMMChannelAsync(&opened, withChannelID: cid, delegate: self)
    channel = opened
    let session = generation
    DispatchQueue.main.asyncAfter(deadline: .now() + 7) { [weak self] in
      guard let self, self.generation == session, self.phase == .opening else { return }
      self.end("No status received. Close other Buds controllers and retry.")
    }
  }

  private func write(_ p: Packet) -> Bool {
    guard let c = channel, c.isOpen() else { return false }
    var bytes = p.bytes
    let size = UInt16(bytes.count)
    return c.writeSync(&bytes, length: size) == 0
  }

  func set(_ key: Setting, _ value: UInt8) {
    guard available, key.accepts(value), state.values[key] != nil, state.values[key] != value else {
      return
    }
    sendSetting(key, value)
  }

  func applyCustom(_ gains: [Int]) {
    guard available, state.values[.eq] != nil, let data = Controls.custom(gains) else { return }
    guard write(data) else {
      end("Couldn’t send the custom EQ.")
      return
    }
    checkingGains = gains
    presetConfirmed = false
    eqReport = "Checking all nine bands…"
    // A gain write has no ACK. Select custom even if already selected,
    // then verify both preset 7 and the nine signed gains from 105.
    sendSetting(.eq, 7)
  }

  private func sendSetting(_ key: Setting, _ value: UInt8) {
    notice = ""
    if key == .eq && checkingGains == nil { eqReport = "" }
    target = value
    pending = key
    ticket += 1
    let request = ticket
    guard write(Controls.encoded(key, value)) else {
      end("Write failed. Reconnect to check settings.")
      return
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
      guard let self, self.ticket == request, self.pending != nil else { return }
      self.end("No confirmation. Reconnect to read the current settings.")
    }
  }

  private func handle(_ p: Packet) {
    if p.id == 97 {
      guard var newState = BudsState(extended: p.body) else {
        retry = false
        end("Unsupported device or status revision. Controls are disabled.")
        return
      }
      newState.curves = state.curves
      newState.custom = state.custom
      state = newState
      if phase == .opening {
        phase = .ready
        _ = write(Packet(105))
      }
      return
    }
    guard phase == .ready else { return }
    if p.id == 194 {
      if heartbeat != nil { motion.receive(p.body) }
      return
    }
    let oldPosition = state.position
    let changed = state.take(p)
    if changed == .spatial { syncSensor() }
    if oldPosition != state.position { notice = "" }
    if let requested = checkingGains {
      if changed == .eq {
        guard state.values[.eq] == 7 else {
          checkingGains = nil
          pending = nil
          eqReport = "The Buds declined the custom preset."
          return
        }
        presetConfirmed = true
        if !write(Packet(105)) { end("Couldn’t verify the equalizer.") }
      } else if p.id == 105 && presetConfirmed {
        let matches = state.custom == requested && state.values[.eq] == 7
        eqReport =
          matches
          ? "All 9 bands verified on your Buds" : "The Buds returned a different curve. Try again."
        checkingGains = nil
        pending = nil
      }
      return
    }
    guard let key = changed, pending == key else { return }
    pending = nil
    if state.values[key] != target {
      notice =
        key == .noise
        ? "Mode unchanged. Check that the earbuds are in your ears."
        : "The earbuds returned a different setting."
    }
  }

  func rfcommChannelData(
    _ c: IOBluetoothRFCOMMChannel!, data ptr: UnsafeMutableRawPointer!, length n: Int
  ) {
    guard let c, let ptr, n > 0 else { return }
    let data = Array(Data(bytes: ptr, count: n))
    DispatchQueue.main.async { [weak self] in
      guard let self, c === self.channel else { return }
      for packet in self.stream.receive(data) where c === self.channel { self.handle(packet) }
    }
  }
  func rfcommChannelClosed(_ c: IOBluetoothRFCOMMChannel!) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let c, c === self.channel else { return }
      self.end("Waiting for your earbuds.")
    }
  }
}
