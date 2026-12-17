import SwiftUI

struct Panel<Content: View>: View {
  @ObservedObject var d: BudsDriver
  let title: String
  @ViewBuilder var content: () -> Content
  @Environment(\.dismiss) var dismiss
  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Text(title).font(.system(size: 22, weight: .bold))
        Spacer()
        Button("Done") { dismiss() }.buttonStyle(SoftPress()).font(
          .system(size: 15, weight: .semibold)
        ).foregroundStyle(blue).keyboardShortcut(.cancelAction)
      }
      content().padding(18).background(
        Color(nsColor: .textBackgroundColor).opacity(0.87), in: RoundedRectangle(cornerRadius: 24)
      )
      .disabled(!d.available)
      if !d.notice.isEmpty { Text(d.notice).foregroundStyle(.secondary) }
    }.padding(24).frame(width: 512).tint(blue)
  }
}

struct Extras: View {
  @ObservedObject var d: BudsDriver
  @State private var draft: Double?
  func row(_ key: Setting, _ title: String, _ detail: String) -> some View {
    HStack {
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.system(size: 14, weight: .semibold))
        Text(detail).foregroundStyle(.secondary).font(.system(size: 12))
      }
      Spacer()
      settingSwitch(d, key, title)
    }.padding(.vertical, 5)
  }
  var body: some View {
    Panel(d: d, title: "Earbud settings") {
      VStack(spacing: 6) {
        row(.voice, "Voice detect", "Switch to ambient sound when you speak.")
        if d.state.values[.voice] == 1 {
          Picker(
            "Return after",
            selection: Binding(
              get: { Int(d.state.values[.duration] ?? 0) }, set: { d.set(.duration, UInt8($0)) })
          ) {
            ForEach(0..<3) { n in Text("\((n+1)*5) sec").tag(n) }
          }.pickerStyle(.segmented).padding(.bottom, 5)
        }
        Divider()
        row(.siren, "Siren detect", "Let outside sound in when a siren is detected.")
        Divider()
        row(
          .oneBud, "Noise controls with one earbud", "Use noise controls with just one earbud in.")
        Divider()
        row(.pause, "Auto-pause", "Pause playback when you take an earbud out.")
        Divider()
        row(.volume, "Adaptive volume", "Adjust listening volume as surroundings change.")
        Divider()
        row(.seamless, "Seamless connection", "Allow switching between paired devices.")
        Divider()
        row(.sidetone, "Ambient sound during calls", "Hear your own voice during calls.")
        Divider()
        HStack {
          Text("Left/right balance").font(.system(size: 14, weight: .semibold))
          Spacer()
          Button("Center") {
            draft = nil
            d.set(.balance, 16)
          }.disabled(d.state.values[.balance] == 16)
        }.padding(.top, 6)
        HStack {
          Text("L")
          Slider(
            value: Binding(
              get: { draft ?? Double(d.state.values[.balance] ?? 16) }, set: { draft = $0 }),
            in: 0...32, step: 1
          ) { editing in
            if !editing, let value = draft {
              d.set(.balance, UInt8(value))
              draft = nil
            }
          }.accessibilityLabel("Audio balance")
          Text("R")
        }
      }
    }
  }
}
