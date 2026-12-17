import Combine
import Foundation
import simd

final class Motion: ObservableObject {
  @Published private(set) var yaw: Float?
  private var origin: simd_quatf?
  private var last = Date.distantPast
  func reset() {
    origin = nil
    yaw = nil
  }
  func expire() { if Date().timeIntervalSince(last) > 1 { reset() } }
  func receive(_ b: [UInt8]) {
    guard b.count >= 10, b[0] == 32 else { return }
    func component(_ i: Int) -> Float {
      Float(Int16(bitPattern: UInt16(b[i]) | UInt16(b[i + 1]) << 8)) / 10000
    }
    let raw = simd_quatf(ix: component(1), iy: component(3), iz: component(5), r: component(7))
    guard (0.85...1.15).contains(raw.length) else { return }
    let q = raw.normalized
    last = Date()
    if origin == nil { origin = q }
    let delta = q * origin!.inverse
    let v = delta.act(SIMD3<Float>(1, 0, 0))
    yaw = atan2(v.y, v.x) * 180 / .pi
  }
}
