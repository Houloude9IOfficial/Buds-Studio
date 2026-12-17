import SwiftUI

struct EQBand: View {
  let name: String
  let gain: Int
  let edit: (Int) -> Void
  @State private var dragging = false
  @Environment(\.accessibilityReduceMotion) var reduce
  func adjust(_ value: Int) { edit(min(10, max(-10, value))) }
  var body: some View {
    VStack(spacing: 9) {
      Text(gain > 0 ? "+\(gain)" : String(gain)).font(.system(size: 13, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(gain == 0 ? Color.secondary : blue)
      ZStack {
        Capsule().fill(Color.secondary.opacity(0.15)).frame(width: 9, height: 170)
        Capsule().fill(blue).frame(width: 9, height: CGFloat(abs(gain)) * 8 + 1).offset(
          y: CGFloat(-gain) * 4)
        Circle().fill(.background).frame(width: 17, height: 17)
          .overlay(Circle().stroke(blue, lineWidth: 3))
          .shadow(color: blue.opacity(0.2), radius: 3, y: 2)
          .scaleEffect(dragging && !reduce ? 1.18 : 1)
          .offset(y: CGFloat(-gain) * 8)
      }.frame(maxWidth: .infinity).frame(height: 184)
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0).onChanged { event in
            dragging = true
            adjust(Int(((92 - event.location.y) / 8).rounded()))
          }.onEnded { _ in dragging = false }
        )
        .animation(reduce || dragging ? nil : .spring(duration: 0.32, bounce: 0.14), value: gain)
      Text(name).font(.system(size: 12)).foregroundStyle(.secondary)
      HStack(spacing: 6) {
        Button {
          adjust(gain - 1)
        } label: {
          Image(systemName: "minus").frame(width: 15, height: 18)
        }
        Button {
          adjust(gain + 1)
        } label: {
          Image(systemName: "plus").frame(width: 15, height: 18)
        }
      }.font(.system(size: 10, weight: .semibold)).buttonStyle(SoftPress()).foregroundStyle(blue)
    }.frame(maxWidth: .infinity)
      .accessibilityElement(children: .ignore).accessibilityLabel("\(name) Hz")
      .accessibilityValue("\(gain) decibels").accessibilityAdjustableAction { dir in
        adjust(gain + (dir == .increment ? 1 : -1))
      }
  }
}

struct Equalizer: View {
  @ObservedObject var d: BudsDriver
  @State private var draft: [Int]?
  @State private var saved = ""
  @State private var shownMessage = false
  @Environment(\.accessibilityReduceMotion) var reduce
  let bands = ["63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
  var selected: Int { Int(d.state.values[.eq] ?? 255) }
  var active: [Int]? {
    if selected == 7 { return d.state.custom }
    return d.state.curves.indices.contains(selected) ? d.state.curves[selected] : nil
  }
  var values: [Int] { draft ?? active ?? Array(repeating: 0, count: 9) }
  var info: String {
    if !saved.isEmpty { return saved }
    if shownMessage && !d.eqReport.isEmpty { return d.eqReport }
    return draft == nil
      ? "Drag any band to create a custom curve."
      : "Applying replaces the custom curve on your Buds."
  }
  func load(_ gains: [Int]?) {
    draft = gains
    saved = ""
    shownMessage = false
  }
  func slotKey(_ n: Int) -> String { "StudioCurve.\(n)" }
  var body: some View {
    Panel(d: d, title: "Equalizer") {
      VStack(spacing: 13) {
        HStack {
          Text(draft == nil ? d.state.eqName : "Custom · Preview").font(
            .system(size: 16, weight: .bold))
          Spacer()
          Text("−10 to +10 dB").foregroundStyle(.secondary).font(.system(size: 12))
        }
        HStack(spacing: 0) {
          ForEach(bands.indices, id: \.self) { i in
            EQBand(name: bands[i], gain: values[i]) { v in
              var updated = values
              updated[i] = v
              load(updated)
            }
          }
        }.disabled(active == nil && draft == nil)
        Divider()
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 7) {
          ForEach(BudsState.presets.indices, id: \.self) { n in
            let on = selected == n && draft == nil
            Button {
              load(nil)
              d.set(.eq, UInt8(n))
            } label: {
              Text(BudsState.presets[n]).font(.system(size: 13, weight: .medium))
                .frame(maxWidth: .infinity).frame(height: 32)
                .foregroundStyle(on ? Color.white : .primary)
                .background(on ? blue : Color.secondary.opacity(0.11), in: Capsule())
            }.buttonStyle(SoftPress()).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
        HStack {
          Menu("Curves") {
            Button("Load from earbuds") { load(d.state.custom) }.disabled(d.state.custom == nil)
            Divider()
            ForEach(1...3, id: \.self) { n in
              let gains = UserDefaults.standard.array(forKey: slotKey(n)) as? [Int]
              Button("Load slot \(n)") { load(gains) }.disabled(
                gains.flatMap(Controls.custom) == nil)
              Button("Save to slot \(n)") {
                UserDefaults.standard.set(values, forKey: slotKey(n))
                saved = "Saved in slot \(n) on this Mac"
              }
            }
          }.frame(width: 97)
          Button("Flat") { load(Array(repeating: 0, count: 9)) }
          Button("Revert") { load(nil) }.disabled(draft == nil)
          Spacer()
          Button {
            guard let draft else { return }
            saved = ""
            shownMessage = true
            d.applyCustom(draft)
          } label: {
            Text("Apply custom").fontWeight(.semibold).foregroundStyle(.white).padding(
              .horizontal, 16
            ).frame(height: 34)
              .background(blue.opacity(draft == nil ? 0.45 : 1), in: Capsule())
          }.buttonStyle(SoftPress()).disabled(draft == nil)
        }
        Text(info).font(.system(size: 12)).foregroundStyle(.secondary)
      }.onChange(of: d.pending) { _, pending in
        if shownMessage && pending == nil && d.state.values[.eq] == 7 && d.state.custom == draft {
          draft = nil
        }
      }
    }
  }
}
