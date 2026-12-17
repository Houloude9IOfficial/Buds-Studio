import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

final class Room: ObservableObject {
  let engine = AVAudioEngine()
  let environment = AVAudioEnvironmentNode()
  let player = AVAudioPlayerNode()
  @Published var status = ""
  @Published var playing = false
  private var generation = 0
  init() {
    engine.attach(player)
    engine.attach(environment)
  }
  func configure(_ format: AVAudioFormat) {
    engine.connect(player, to: environment, format: format)
    engine.connect(
      environment, to: engine.mainMixerNode,
      format: AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2))
    environment.outputType = .headphones
    player.sourceMode = .pointSource
    player.renderingAlgorithm = .HRTFHQ
    player.volume = 0.55
  }
  func aim(_ degrees: Double) {
    let a = Float(degrees) * .pi / 180
    player.position = AVAudio3DPoint(x: sin(a), y: 0, z: -cos(a))
  }
  func stop() {
    generation += 1
    player.stop()
    engine.stop()
    playing = false
    status = ""
  }
  func choose() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.audio]
    guard panel.runModal() == .OK, let url = panel.url else { return }
    stop()
    do {
      let file = try AVAudioFile(forReading: url)
      guard file.length > 0, (1...2).contains(file.processingFormat.channelCount) else {
        status = "Choose a mono or stereo file."
        return
      }
      configure(file.processingFormat)
      let token = generation
      player.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
        DispatchQueue.main.async {
          guard let self, self.generation == token else { return }
          self.stop()
        }
      }
      try engine.start()
      player.play()
      playing = true
      status = url.lastPathComponent
    } catch {
      stop()
      status = error.localizedDescription
    }
  }
}

#if !ROOM_TEST
  struct SpatialPanel: View {
    @ObservedObject var d: BudsDriver
    @StateObject private var room = Room()
    @State private var angle = 0.0
    var flags: UInt8 { d.state.values[.spatial] ?? 0 }
    var body: some View {
      Panel(d: d, title: "360 audio") {
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Text("360 audio on earbuds").font(.headline)
            Spacer()
            Toggle(
              "360 audio",
              isOn: Binding(get: { flags & 1 != 0 }, set: { d.set(.spatial, $0 ? flags | 1 : 0) })
            ).toggleStyle(StudioSwitch())
          }
          HStack {
            Text("Head tracking").font(.headline)
            Spacer()
            Toggle(
              "Head tracking",
              isOn: Binding(get: { flags == 3 }, set: { d.set(.spatial, $0 ? 3 : 1) })
            ).toggleStyle(StudioSwitch()).disabled(flags & 1 == 0)
          }
          Divider()
          HStack {
            Text("System-wide audio").font(.headline)
            Spacer()
            Toggle(
              "System-wide audio",
              isOn: Binding(
                get: { d.routing },
                set: { on in
                  room.stop()
                  d.spatialOutput(on)
                })
            ).toggleStyle(StudioSwitch())
          }
          Text(
            d.routeMessage.isEmpty
              ? "Route other apps to the Buds. Enable both switches above for head tracking."
              : d.routeMessage
          ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          Divider()
          if !d.routing {
            Text("Spatial player").font(.title2.bold())
            Text(
              "Play one local file using Apple’s binaural renderer on the default output."
            ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
          Compass(motion: d.motion, angle: angle, room: room, tracking: flags == 3)
          if !d.routing {
            HStack {
              Text("Source angle")
              Slider(value: $angle, in: -180...180, step: 1)
              Text("\(Int(angle))°").monospacedDigit().frame(width: 44)
            }
            HStack {
              Button(room.playing ? "Stop" : "Play audio file…") {
                if room.playing { room.stop() } else { room.choose() }
              }
              Text(room.status).lineLimit(1).truncationMode(.middle)
            }
          }
          Divider()
          Text("SSC UHQ unavailable on this Mac").font(.headline)
          Text(
            "The 360 setting does not enable Samsung’s Galaxy audio renderer or 24-bit / 96 kHz Bluetooth codec."
          ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.disabled(d.state.values[.spatial] == nil)
      }.onAppear {
        d.listen(true)
        room.aim(angle)
      }
      .onDisappear {
        room.stop()
        d.listen(false)
      }
      .onChange(of: d.phase) { _, phase in
        if phase != .ready { room.stop() } else { d.listen(true) }
      }
    }
  }

  struct Compass: View {
    @ObservedObject var motion: Motion
    let angle: Double
    let room: Room
    let tracking: Bool
    var direction: Double { angle + Double(motion.yaw ?? 0) }
    var body: some View {
      HStack(spacing: 18) {
        ZStack {
          Circle().stroke(blue.opacity(0.35), lineWidth: 2)
          Image(systemName: "headphones").font(.title)
          Image(systemName: "speaker.wave.2.fill").foregroundStyle(blue).offset(y: -44)
            .rotationEffect(.degrees(direction))
        }.frame(width: 90, height: 90).padding(10)
        VStack(alignment: .leading, spacing: 10) {
          Text(
            motion.yaw.map { "Head rotation  \(Int($0))°" }
              ?? (tracking ? "Waiting for motion…" : "Fixed position")
          ).monospacedDigit()
          Button("Recenter") { motion.reset() }.disabled(motion.yaw == nil)
        }
      }.onChange(of: direction, initial: true) { _, v in room.aim(v) }
    }
  }
#endif
