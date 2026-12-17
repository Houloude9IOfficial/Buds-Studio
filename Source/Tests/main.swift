import Foundation

// Offline regression tests. No Bluetooth access.
precondition(Packet.checksum(Array("123456789".utf8)) == 0x31c3)
let anc = Packet(120, [1])
let off = Packet(120, [0])
var stream = PacketStream()
for bytes in [
  anc, off, Packet(105), Packet(119, [3]), Packet(244, [UInt8](repeating: 0xfd, count: 730)),
] {
  for cut in 0..<bytes.bytes.count {
    var reader = PacketStream()
    precondition(reader.receive(Array(bytes.bytes.prefix(cut))).isEmpty)
    precondition(reader.receive(Array(bytes.bytes.dropFirst(cut))) == [bytes])
  }
}
var bad = anc.bytes
bad[4] ^= 0x10
var response = Packet(66, [120, 1]).bytes
response[2] |= 0x10
precondition(
  stream.receive([0, 5, 0xfd, 0, 0] + bad + response + off.bytes) == [Packet(66, [120, 1]), off])
var fragment = response
fragment[2] |= 0x20
precondition(stream.receive(fragment).isEmpty)
print("PASS · checksum, all split points, coalescing, corrupt frames and fragmentation")

var payload = [UInt8](repeating: 0, count: 62)
for (i, v) in [0: 4, 1: 13, 2: 76, 3: 78, 6: 17, 9: 1, 12: 1, 23: 2, 24: 4, 25: 16, 28: 1, 46: 1] {
  payload[i] = UInt8(v)
}
var state = BudsState(extended: payload)!
precondition(state.batteries == [76, 78, nil] && state.position == [1, 1])
precondition(state.mode == .anc && state.eqName == "Bass boost")
precondition(state.values[.anc] == 4 && state.values[.ambient] == 2 && state.values[.balance] == 16)
precondition(state.values[.oneBud] == 1 && state.values[.pause] == 1)
precondition(BudsState(extended: Array(payload.prefix(52))) == nil)
payload[1] = 11
precondition(BudsState(extended: payload) == nil)
payload[1] = 13
payload[0] = 5
precondition(BudsState(extended: payload) == nil)
print("PASS · status, missing case, model and revision checks")

_ = state.take(Packet(96, [1, 70, 72, 1, 1, 0x31, 90, 16]))
precondition(state.batteries == [70, 72, 90] && state.position == [3, 1] && state.charge == 16)
precondition(state.take(Packet(119, [2])) == .noise && state.mode == .ambient)
precondition(state.take(Packet(66, [120, 0])) == .noise && state.mode == .off)
precondition(state.take(Packet(66, [120, 255])) == nil && state.mode == .off)
for key in Setting.allCases {
  if key != .gestures && key != .cycles { precondition(!key.accepts(255)) }
  for value in UInt8.min...UInt8.max where key.accepts(value) {
    precondition(state.take(Packet(66, [key.rawValue] + Controls.encoded(key, value).body)) == key)
    precondition(state.values[key] == value)
  }
}
for id: UInt8 in [66, 96, 97, 105, 119] { precondition(state.take(Packet(id)) == nil) }
var curves = [UInt8](repeating: 0, count: 56)
curves[0] = 6
curves[1] = 9
curves[10] = 251
_ = state.take(Packet(105, curves))
precondition(state.curves.count == 6 && state.curves[1][8] == -5 && state.curves[0][8] == 0)
print("PASS · power, wear, mode events, all setting acknowledgments and signed EQ gains")
let masks: [UInt8] = [247, 251, 253, 239, 223, 191]
for (index, disabled) in [1, 2, 3, 5, 6, 7].enumerated() {
  var payload: [UInt8] = [0, 1, 1, 1, 1, 1, 1, 1]
  payload[disabled] = 0
  precondition(Controls.encoded(.gestures, masks[index]) == Packet(144, payload))
  precondition(state.take(Packet(66, [144] + payload)) == .gestures)
  precondition(state.values[.gestures] == masks[index])
}
precondition(Controls.encoded(.cycles, 253) == Packet(121, [15, 13]))
precondition(state.take(Packet(66, [121, 15, 9])) == .cycles && state.values[.cycles] == 249)
precondition(!Setting.cycles.accepts(0x18))
precondition(state.take(Packet(66, [144, 0])) == nil)
precondition(state.take(Packet(66, [175, 0])) == .seamless && state.values[.seamless] == 1)
let example = [1, 1, 0, 0, -1, -1, 0, 0, 1]
precondition(Controls.custom(example) == Packet(137, [9, 1, 1, 0, 0, 255, 255, 0, 0, 1]))
precondition(Controls.custom([1]) == nil && Controls.custom(Array(repeating: 11, count: 9)) == nil)
curves.replaceSubrange(47..., with: [1, 1, 0, 0, 255, 255, 0, 0, 1])
_ = state.take(Packet(105, curves))
precondition(state.custom == example)
print("PASS · live gesture masks, cycle packing, seamless connection and nine-band readback")
precondition(Controls.encoded(.spatial, 3) == Packet(124, [1, 1]))
precondition(state.take(Packet(66, [124, 1, 0])) == .spatial && state.values[.spatial] == 1)
precondition(state.take(Packet(66, [124, 1, 2])) == nil)
