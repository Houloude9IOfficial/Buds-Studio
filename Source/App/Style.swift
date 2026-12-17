import SwiftUI

struct StudioSwitch: ToggleStyle {
  @Environment(\.accessibilityReduceMotion) var reduce
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      Capsule().fill(configuration.isOn ? blue : Color.secondary.opacity(0.52))
        .frame(width: 44, height: 24)
        .overlay {
          Circle().fill(.white).frame(width: 18, height: 18)
            .shadow(color: .black.opacity(0.14), radius: 1, y: 1)
            .offset(x: configuration.isOn ? 10 : -10)
        }
        .animation(reduce ? nil : .spring(duration: 0.28, bounce: 0.23), value: configuration.isOn)
    }.buttonStyle(SoftPress()).accessibilityRepresentation {
      Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
    }
  }
}

struct SoftPress: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var reduce
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduce ? 0.965 : 1)
      .animation(reduce ? nil : .spring(duration: 0.21), value: configuration.isPressed)
  }
}

struct SoundField: View {
  let mode: Noise?
  let art: NSImage
  @Environment(\.accessibilityReduceMotion) var reduce
  @State private var hovering = false
  @State private var shown = false
  var hue: Color {
    switch mode {
    case .anc: return blue
    case .ambient: return .teal
    case .adaptive: return .indigo
    default: return .secondary
    }
  }
  var body: some View {
    ZStack {
      Circle().fill(
        RadialGradient(
          colors: [hue.opacity(0.24), hue.opacity(0)], center: .center, startRadius: 20,
          endRadius: 172)
      ).frame(width: 350)
      ForEach(0..<4) { i in
        let diameter = CGFloat(218 + 36 * i)
        Circle().stroke(
          hue.opacity(mode == .off || mode == nil ? 0.055 : 0.25 - Double(i) * 0.043),
          lineWidth: 1.2
        )
        .frame(width: diameter, height: diameter)
        .scaleEffect(mode == .anc ? 0.93 : 1)
        .keyframeAnimator(initialValue: CGFloat(1), trigger: mode) { [reduce] view, scale in
          view.scaleEffect(reduce ? 1 : scale)
        } keyframes: { _ in
          LinearKeyframe(1, duration: Double(i) * 0.045)
          CubicKeyframe(1.115, duration: 0.27)
          SpringKeyframe(1, duration: 0.49, spring: .smooth)
        }
      }
      Image(nsImage: art).resizable().scaledToFit().frame(width: 302)
        .shadow(color: .black.opacity(0.2), radius: hovering ? 20 : 13, y: hovering ? 23 : 15)
        .offset(y: reduce ? 0 : (hovering ? -7 : shown ? 0 : 13))
        .scaleEffect(reduce ? 1 : hovering ? 1.035 : shown ? 1 : 0.91)
        .animation(reduce ? nil : .spring(duration: 0.48, bounce: 0.28), value: hovering)
        .animation(reduce ? nil : .spring(duration: 0.68, bounce: 0.3), value: shown)
        .onHover { hovering = $0 }.onAppear { shown = true }
    }.frame(width: 350, height: 318).accessibilityHidden(true)
      .animation(reduce ? nil : .easeInOut(duration: 0.36), value: mode)
  }
}
