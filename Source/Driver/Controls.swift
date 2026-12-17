import Foundation

enum BudGesture: UInt8, CaseIterable {
  case single = 8
  case double = 4
  case triple = 2
  case swipe = 64
  case answer = 16
  case reject = 32
}

// On revision 4 the eight-byte form leaves quick launch and other optional
// fields untouched. Bit 0 (hold) is always on with the current firmware.
enum Controls {
  static let order: [UInt8] = [8, 4, 2, 1, 16, 32, 64]
  static func encoded(_ key: Setting, _ value: UInt8) -> Packet {
    let payload: [UInt8]
    switch key {
    case .spatial: payload = [value & 1, value >> 1]
    case .gestures: payload = [value & 128 == 0 ? 1 : 0] + order.map { value & $0 == 0 ? 0 : 1 }
    case .cycles: payload = [value >> 4, value & 15]
    case .seamless: payload = [value ^ 1]
    default: payload = [value]
    }
    return Packet(key.rawValue, payload)
  }
  static func ack(_ b: [UInt8]) -> (Setting, UInt8)? {
    guard let id = b.first, let key = Setting(rawValue: id) else { return nil }
    let value: UInt8
    switch key {
    case .spatial:
      guard b.count == 3, b[1] < 2, b[2] < 2 else { return nil }
      value = b[1] | (b[2] << 1)
    case .gestures:
      guard b.count == 9, b.dropFirst().allSatisfy({ $0 <= 1 }) else { return nil }
      var mask: UInt8 = b[1] == 0 ? 128 : 0
      for (i, bit) in order.enumerated() where b[i + 2] == 1 { mask |= bit }
      value = mask
    case .cycles:
      guard b.count == 3, b[1] < 16, b[2] < 16 else { return nil }
      value = (b[1] << 4) | b[2]
    default:
      guard b.count == 2 else { return nil }
      value = key == .seamless ? b[1] ^ 1 : b[1]
    }
    return key.accepts(value) ? (key, value) : nil
  }
  static func custom(_ gains: [Int]) -> Packet? {
    guard gains.count == 9, gains.allSatisfy({ (-10...10).contains($0) }) else { return nil }
    return Packet(137, [9] + gains.map { UInt8(bitPattern: Int8($0)) })
  }
}
