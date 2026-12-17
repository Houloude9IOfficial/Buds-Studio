import Foundation

struct Packet: Equatable {
  let id: UInt8
  let body: [UInt8]
  init(_ id: UInt8, _ body: [UInt8] = []) {
    self.id = id
    self.body = body
  }

  static func checksum(_ bytes: [UInt8]) -> UInt16 {
    var sum: UInt16 = 0
    for b in bytes {
      sum ^= UInt16(b) << 8
      for _ in 0..<8 {
        sum = (sum << 1) ^ (sum & 0x8000 == 0 ? 0 : 0x1021)
      }
    }
    return sum
  }

  var bytes: [UInt8] {
    let n = body.count + 3
    precondition(n <= 1023)
    let check = Self.checksum([id] + body)
    let prefix: [UInt8] = [0xfd, UInt8(truncatingIfNeeded: n), UInt8(n >> 8), id]
    return prefix + body + [UInt8(truncatingIfNeeded: check), UInt8(check >> 8), 0xdd]
  }
}

struct PacketStream {
  private var buffer = [UInt8]()
  mutating func receive(_ data: [UInt8]) -> [Packet] {
    buffer += data
    var packets = [Packet]()
    while let first = buffer.firstIndex(of: 0xfd) {
      buffer.removeFirst(first)
      guard buffer.count >= 3 else { return packets }
      let n = Int(buffer[1]) + (Int(buffer[2] & 3) << 8)
      guard n >= 3 else {
        buffer.removeFirst()
        continue
      }
      guard buffer.count >= n + 4 else { return packets }
      let expected = UInt16(buffer[n + 1]) | (UInt16(buffer[n + 2]) << 8)
      guard buffer[n + 3] == 0xdd, Packet.checksum(Array(buffer[3...n])) == expected else {
        buffer.removeFirst()
        continue
      }
      // Ignore fragmented transfers. Settings fit in one message.
      if buffer[2] & 0x20 == 0 {
        packets.append(Packet(buffer[3], Array(buffer[4..<(n + 1)])))
      }
      buffer.removeFirst(n + 4)
    }
    buffer.removeAll(keepingCapacity: true)
    return packets
  }
}
