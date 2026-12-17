import SwiftUI

struct Gestures: View {
  @ObservedObject var d: BudsDriver
  @State private var side = 1
  @Environment(\.accessibilityReduceMotion) var reduce

  var mask: UInt8 { d.state.values[.gestures] ?? 0 }
  var cycles: UInt8 { d.state.values[.cycles] ?? 0 }
  var active: UInt8 { side == 0 ? cycles >> 4 : cycles & 15 }
  func control(_ gesture: BudGesture, _ label: String, _ action: String) -> some View {
    HStack(spacing: 8) {
      Text(label).font(.system(size: 14, weight: .medium))
      Spacer()
      Text(action).foregroundStyle(.secondary).font(.system(size: 13))
      Toggle(
        label,
        isOn: Binding(
          get: { mask & gesture.rawValue != 0 },
          set: { enabled in
            let bit = gesture.rawValue
            d.set(.gestures, enabled ? mask | bit : mask & ~bit)
          })
      ).labelsHidden().toggleStyle(StudioSwitch()).padding(.leading, 6)
    }.frame(height: 34)
  }

  var body: some View {
    Panel(d: d, title: "Earbud controls") {
      VStack(alignment: .leading, spacing: 7) {
        Text("Media").font(.headline).foregroundStyle(.secondary)
        control(.single, "Single pinch", "Play or pause")
        control(.double, "Double pinch", "Next track")
        control(.triple, "Triple pinch", "Previous track")
        control(.swipe, "Swipe", "Volume")
        Divider()
        Text("Calls").font(.headline).foregroundStyle(.secondary).padding(.top, 5)
        control(.answer, "Pinch", "Answer or end")
        control(.reject, "Pinch and hold", "Reject")
        Divider()
        HStack {
          Text("Hold to switch modes").font(.system(size: 15, weight: .semibold))
          Spacer()
          Picker("Earbud", selection: $side) {
            Text("Left").tag(0)
            Text("Right").tag(1)
          }.pickerStyle(.segmented).labelsHidden().frame(width: 145)
        }.padding(.top, 9)
        Text(
          d.state.holdActions[side] == 2
            ? "Choose at least two modes for this earbud."
            : "This side has another shortcut. The cycle applies when assigned to noise control on your phone."
        )
        .foregroundStyle(.secondary).font(.system(size: 12)).fixedSize(
          horizontal: false, vertical: true
        ).frame(height: 32, alignment: .leading)
        HStack(spacing: 6) {
          ForEach(Noise.allCases, id: \.self) { mode in
            let bit: UInt8 = mode == .anc ? 8 : mode == .off ? 4 : mode == .adaptive ? 2 : 1
            let on = active & bit != 0
            let locked = on && active.nonzeroBitCount <= 2
            Button {
              d.set(.cycles, cycles ^ (side == 0 ? bit << 4 : bit))
            } label: {
              VStack(spacing: 5) {
                Image(systemName: mode.symbol).font(.system(size: 17))
                Text(mode.name).font(.system(size: 12, weight: .medium))
              }.frame(maxWidth: .infinity).padding(.vertical, 10)
                .foregroundStyle(on ? Color.white : .primary)
                .background(
                  on ? blue : Color.secondary.opacity(0.13), in: RoundedRectangle(cornerRadius: 16))
            }.buttonStyle(SoftPress()).disabled(locked || cycles == 0)
              .accessibilityAddTraits(on ? .isSelected : [])
              .help(locked ? "Add another mode before removing this one" : mode.title)
          }
        }.animation(reduce ? nil : .smooth(duration: 0.23), value: active)
      }
    }
    .onAppear { if d.state.holdActions == [2, 2] { side = 0 } }
  }
}
