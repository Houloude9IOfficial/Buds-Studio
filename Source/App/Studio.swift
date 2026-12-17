import SwiftUI

@main
struct Studio: App {
  @StateObject private var driver = BudsDriver()
  var body: some Scene {
    Window("Buds Studio", id: "studio") {
      Dashboard(d: driver)
        .onAppear { driver.start() }
    }
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentSize)
    MenuBarExtra("Buds Studio", systemImage: "earbuds") {
      QuickMenu(d: driver)
    }
  }
}

struct QuickMenu: View {
  @ObservedObject var d: BudsDriver
  @Environment(\.openWindow) var open
  var body: some View {
    Text(d.name)
    if d.routing { Button("Stop system-wide audio") { d.spatialOutput(false) } }
    if d.phase == .ready {
      Text(
        "L \(power(d.state.batteries[0]))    R \(power(d.state.batteries[1]))    Case \(power(d.state.batteries[2]))"
      )
      Divider()
      ForEach(Noise.allCases, id: \.self) { mode in
        Button {
          d.set(.noise, mode.rawValue)
        } label: {
          if d.state.mode == mode {
            Label(mode.title, systemImage: "checkmark")
          } else {
            Text(mode.title)
          }
        }.disabled(!d.available)
      }
      Menu("Equalizer") {
        ForEach(BudsState.presets.indices, id: \.self) { n in
          Button((d.state.values[.eq] == UInt8(n) ? "✓  " : "") + BudsState.presets[n]) {
            d.set(.eq, UInt8(n))
          }
        }
      }.disabled(!d.available)
    } else {
      Button(d.phase == .opening ? "Connecting…" : "Connect") { d.connect() }.disabled(
        d.phase == .opening)
    }
    if !d.notice.isEmpty { Text(d.notice) }
    Divider()
    Button("Open Buds Studio") {
      open(id: "studio")
      NSApp.activate(ignoringOtherApps: true)
    }
    Button("Quit Buds Studio") { NSApp.terminate(nil) }.keyboardShortcut("q")
  }
}

func power(_ value: UInt8?) -> String { value.map { "\($0)%" } ?? "—" }
extension Noise {
  var title: String {
    switch self {
    case .anc: return "Active noise cancelling"
    case .ambient: return "Ambient sound"
    default: return name
    }
  }
  var symbol: String {
    switch self {
    case .off: return "circle.slash"
    case .adaptive: return "waveform.path"
    case .ambient: return "ear"
    case .anc: return "waveform.slash"
    }
  }
}

let blue = Color(red: 0.20, green: 0.415, blue: 0.99)
struct Dashboard: View {
  private static let artwork: NSImage = {
    guard let file = Bundle.main.url(forResource: "Buds", withExtension: "png"),
      let image = NSImage(contentsOf: file)
    else {
      return NSImage(systemSymbolName: "headphones", accessibilityDescription: nil)!
    }
    return image
  }()
  @ObservedObject var d: BudsDriver
  @Environment(\.colorScheme) var scheme
  @Environment(\.accessibilityReduceMotion) var reduce
  @Namespace private var selection
  @State private var spatial = false
  @State private var gestures = false
  @State private var more = false
  @State private var eq = false
  var accent: Color { scheme == .dark ? Color(red: 0.47, green: 0.69, blue: 1) : blue }
  var surface: Color { scheme == .dark ? Color(white: 0.098) : .white }
  var body: some View {
    HStack(spacing: 18) {
      device.frame(width: 364)
      VStack(spacing: 14) {
        noisePanel
        soundPanel
      }
      .disabled(!d.available)
    }
    .padding(.leading, 16).padding(.trailing, 26).padding(.top, 30).padding(.bottom, 26)
    .frame(width: 904, height: 634)
    .background {
      ZStack {
        (scheme == .dark ? Color.black : Color(red: 0.949, green: 0.954, blue: 0.972))
        RadialGradient(
          colors: [accent.opacity(0.085), accent.opacity(0)], center: UnitPoint(x: 0.21, y: 0.46),
          startRadius: 0, endRadius: 310)
      }.ignoresSafeArea()
    }
    .tint(blue)
    .sheet(isPresented: $spatial) { SpatialPanel(d: d) }
    .sheet(isPresented: $gestures) { Gestures(d: d) }
    .sheet(isPresented: $more) { Extras(d: d) }
    .sheet(isPresented: $eq) { Equalizer(d: d) }
  }

  var device: some View {
    VStack(spacing: 0) {
      Spacer()
      Text(d.name).font(.system(size: 28, weight: .bold, design: .rounded)).lineLimit(1)
        .minimumScaleFactor(0.7)
      HStack(spacing: 7) {
        Circle().fill(d.phase == .ready ? Color.green : .secondary).frame(width: 8, height: 8)
        Text(d.phase.rawValue).font(.system(size: 14, weight: .medium))
        if d.phase == .ready {
          let worn = d.state.position.filter { $0 == 1 }.count
          if worn > 0 {
            Text("·  \(worn == 2 ? "Both in use" : "One in use")").foregroundStyle(.secondary)
          }
        }
      }.padding(.top, 8)
      SoundField(mode: d.state.mode, art: Self.artwork).padding(.vertical, 14)
      HStack(spacing: 0) {
        ForEach(0..<3) { n in
          if n > 0 { Divider().frame(height: 31) }
          VStack(spacing: 6) {
            Text(["Left", "Right", "Case"][n]).foregroundStyle(.secondary)
            HStack(spacing: 5) {
              let charging = d.state.charge & [16, 4, 1][n] != 0
              let value = d.state.batteries[n]
              Image(
                systemName: charging
                  ? "battery.100.bolt" : "battery.\(min(4, (Int(value ?? 0)+12)/25)*25)"
              )
              .symbolRenderingMode(.palette)
              .foregroundStyle(
                value == nil ? .secondary : ((value ?? 0) < 20 ? Color.orange : Color.green),
                .secondary
              )
              .font(.system(size: 16))
              Text(power(value)).contentTransition(.numericText()).animation(
                reduce ? nil : .smooth, value: value
              ).font(.system(size: 16, weight: .semibold)).monospacedDigit()
            }
          }.frame(maxWidth: .infinity)
        }
      }.padding(.vertical, 15).background(
        surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 24)
      ).padding(.horizontal, 12)
      Spacer()
      if !d.notice.isEmpty {
        Text(d.notice).font(.system(size: 12)).multilineTextAlignment(.center).foregroundStyle(
          .secondary
        ).fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 18) {
        Button {
          d.connect()
        } label: {
          Label(d.phase == .ready ? "Refresh" : "Connect", systemImage: "arrow.clockwise")
        }.disabled(d.phase == .opening || d.pending != nil)
        Button {
          NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
        } label: {
          Label("Bluetooth", systemImage: "arrow.up.right")
        }
      }.buttonStyle(.plain).foregroundStyle(accent).font(.system(size: 13, weight: .semibold))
        .padding(.top, 14)
      Spacer().frame(height: 10)
    }
  }

  var noisePanel: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("Noise controls").font(.system(size: 21, weight: .bold))
        Spacer()
        if d.pending != nil { ProgressView().controlSize(.small) }
      }
      HStack(spacing: 0) {
        ForEach(Noise.allCases, id: \.self) { mode in
          let selected = d.state.mode == mode
          Button {
            d.set(.noise, mode.rawValue)
          } label: {
            VStack(spacing: 9) {
              Image(systemName: mode.symbol).font(.system(size: 23, weight: .medium))
                .foregroundStyle(selected ? Color.white : .primary)
                .frame(width: 54, height: 54)
                .background {
                  Circle().fill(Color.secondary.opacity(0.11))
                  if selected {
                    Circle().fill(blue).matchedGeometryEffect(id: "mode", in: selection)
                  }
                }
              Text(mode.name).foregroundStyle(selected ? accent : .primary)
                .font(.system(size: 13, weight: selected ? .bold : .medium))
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
          }.buttonStyle(SoftPress()).help(mode.title).accessibilityLabel(mode.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
      }.padding(.top, 20).padding(.bottom, 22).animation(
        reduce ? nil : .spring(duration: 0.36, bounce: 0.22), value: d.state.mode)
      Divider()
      strength(.anc, "ANC strength")
      strength(.ambient, "Ambient sound")
    }
    .padding(.horizontal, 24).padding(.vertical, 22)
    .frame(maxHeight: .infinity, alignment: .center)
    .background(surface, in: RoundedRectangle(cornerRadius: 26))
  }

  func strength(_ key: Setting, _ title: String) -> some View {
    HStack(spacing: 6) {
      Text(title).font(.system(size: 14, weight: .medium)).frame(width: 124, alignment: .leading)
      ForEach(0..<5) { n in
        let current = Int(d.state.values[key] ?? 255)
        Button {
          d.set(key, UInt8(n))
        } label: {
          Capsule().fill(current <= 4 && n <= current ? blue : Color.secondary.opacity(0.18))
            .frame(height: 9).overlay(alignment: .trailing) {
              if current == n {
                Circle().fill(Color(nsColor: .windowBackgroundColor)).frame(width: 13, height: 13)
                  .overlay(Circle().stroke(blue, lineWidth: 3)).matchedGeometryEffect(
                    id: key, in: selection)
              }
            }.frame(height: 25).contentShape(Rectangle())
        }.buttonStyle(.plain).help("\(title) · \(n+1) of 5")
          .accessibilityLabel("\(title) \(n+1)").accessibilityAddTraits(
            current == n ? .isSelected : [])
      }
      Text(d.state.values[key].map { String($0 + 1) } ?? "—").monospacedDigit().fontWeight(
        .semibold
      ).frame(width: 21)
    }.padding(.top, 15).animation(reduce ? nil : .spring(duration: 0.3), value: d.state.values[key])
      .disabled(d.state.values[key] == nil)
  }

  func rowLabel(_ icon: String, _ title: String, _ color: Color) -> some View {
    HStack(spacing: 13) {
      Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
        .frame(width: 32, height: 32).background(color, in: Circle())
      Text(title).font(.system(size: 15, weight: .medium))
      Spacer()
    }
  }
  var soundPanel: some View {
    VStack(spacing: 0) {
      Button {
        eq = true
      } label: {
        HStack {
          rowLabel("slider.vertical.3", "Equalizer", Color.indigo)
          Text(d.state.eqName).foregroundStyle(accent)
          Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.frame(height: 50).contentShape(Rectangle())
      }
      Divider().padding(.leading, 45)
      HStack {
        rowLabel("waveform", "Voice detect", Color.teal)
        settingSwitch(d, .voice, "Voice detect")
      }.frame(height: 50)
      Divider().padding(.leading, 45)
      Button {
        spatial = true
      } label: {
        HStack {
          rowLabel("rotate.3d", "360 audio", .purple)
          Text(
            d.state.values[.spatial] == 3
              ? "Tracking" : d.state.values[.spatial] == 1 ? "On" : "Off"
          ).foregroundStyle(accent)
          Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.frame(height: 50).contentShape(Rectangle())
      }
      Divider().padding(.leading, 45)
      Button {
        gestures = true
      } label: {
        HStack {
          rowLabel("hand.pinch.fill", "Earbud controls", Color.orange)
          Text("Gestures").foregroundStyle(.secondary)
          Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.frame(height: 50).contentShape(Rectangle())
      }
      Divider().padding(.leading, 45)
      Button {
        more = true
      } label: {
        HStack {
          rowLabel("gearshape.fill", "Earbud settings", blue)
          Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.frame(height: 50).contentShape(Rectangle())
      }
    }.buttonStyle(SoftPress()).padding(.horizontal, 24).padding(.vertical, 9)
      .background(surface, in: RoundedRectangle(cornerRadius: 26))
  }
}

func settingSwitch(_ d: BudsDriver, _ key: Setting, _ label: String) -> some View {
  Toggle(label, isOn: Binding(get: { d.state.values[key] == 1 }, set: { d.set(key, $0 ? 1 : 0) }))
    .labelsHidden().toggleStyle(StudioSwitch()).disabled(d.state.values[key] == nil || !d.available)
}
