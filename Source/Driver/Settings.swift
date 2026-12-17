import Foundation

// Wire values are distinct from the order shown in the app.
enum Noise: UInt8, CaseIterable {
  case off = 0
  case ambient = 2
  case adaptive = 3
  case anc = 1
  var name: String {
    switch self {
    case .off: return "Off"
    case .ambient: return "Ambient"
    case .adaptive: return "Adaptive"
    case .anc: return "ANC"
    }
  }
}

enum Setting: UInt8, CaseIterable {
  case spatial = 124
  case noise = 120
  case anc = 131
  case ambient = 132
  case eq = 134
  case balance = 143
  case voice = 122
  case duration = 123
  case siren = 222
  case oneBud = 111
  case pause = 108
  case volume = 217
  case sidetone = 139
  case gestures = 144
  case cycles = 121
  case seamless = 175

  var offset: Int {
    switch self {
    case .spatial: return 35
    case .noise: return 12
    case .anc: return 24
    case .ambient: return 23
    case .eq: return 9
    case .balance: return 25
    case .voice: return 26
    case .duration: return 27
    case .siren: return 52
    case .oneBud: return 28
    case .pause: return 46
    case .volume: return 50
    case .sidetone: return 33
    case .gestures: return 10
    case .cycles: return 21
    case .seamless: return 19
    }
  }
  func accepts(_ value: UInt8) -> Bool {
    switch self {
    case .spatial: return value <= 3
    case .noise: return value <= 3
    case .anc, .ambient: return value <= 4
    case .eq: return value <= 5 || value == 7
    case .balance: return value <= 32
    case .duration: return value <= 2
    case .cycles: return (value >> 4).nonzeroBitCount >= 2 && (value & 15).nonzeroBitCount >= 2
    case .gestures: return true
    default: return value <= 1
    }
  }
}

struct BudsState {
  static let presets = ["Balanced", "Bass boost", "Soft", "Dynamic", "Clear", "Treble boost"]
  var values = [Setting: UInt8]()
  var batteries: [UInt8?] = [nil, nil, nil]
  var position: [UInt8] = [0, 0]
  var charge: UInt8 = 0
  var holdActions: [UInt8] = [0, 0]
  var custom: [Int]?
  var curves: [[Int]] = []
  var mode: Noise? { values[.noise].flatMap(Noise.init) }
  var eqName: String {
    guard let n = values[.eq] else { return "Unavailable" }
    return n == 7 ? "Custom" : Self.presets[Int(n)]
  }

  init() {}
  // SM-R640, extended status layout observed on protocol revision 4.
  init?(extended b: [UInt8]) {
    guard b.count >= 53, b[0] == 4, b[1] == 13 else { return nil }
    for key in Setting.allCases where key.accepts(b[key.offset]) {
      values[key] = key == .seamless ? b[key.offset] ^ 1 : b[key.offset]
    }
    values[.spatial] = b[35] <= 1 && b[42] <= 1 ? b[35] | (b[42] << 1) : nil
    holdActions = [b[11] >> 4, b[11] & 15]
    updatePower(b[2], b[3], b[7], b[6], b[43])
  }
  private mutating func updatePower(
    _ left: UInt8, _ right: UInt8, _ box: UInt8, _ wear: UInt8, _ charging: UInt8
  ) {
    position = [wear >> 4, wear & 15]
    batteries = [left, right, box].map { (1...100).contains($0) ? $0 : nil }
    charge = charging
  }

  // Return the property explicitly confirmed by a notification/ack.
  mutating func take(_ packet: Packet) -> Setting? {
    let b = packet.body
    switch packet.id {
    case 96 where b.count >= 8:
      updatePower(b[1], b[2], b[6], b[5], b[7])
    case 119 where b.count >= 1 && b[0] <= 3:
      values[.noise] = b[0]
      return .noise
    case 66:
      guard let (key, value) = Controls.ack(b) else { return nil }
      values[key] = value
      return key
    case 105 where b.count == 56 && b[0] == 6 && b[1] == 9:
      let gains = b.suffix(9).map { Int(Int8(bitPattern: $0)) }
      custom = Controls.custom(gains) == nil ? nil : gains
      // The first preset is flat and is omitted from the table.
      let table = b[2..<47].map { Int(Int8(bitPattern: $0)) }
      guard table.allSatisfy({ abs($0) <= 10 }) else { return nil }
      curves =
        [Array(repeating: 0, count: 9)]
        + stride(from: 0, to: 45, by: 9).map { Array(table[$0..<($0 + 9)]) }
    default: break
    }
    return nil
  }
}
