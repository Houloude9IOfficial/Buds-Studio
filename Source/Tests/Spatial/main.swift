import AVFoundation

let motion = Motion()
motion.receive([32, 118, 22, 38, 238, 128, 229, 11, 0, 236])
precondition(abs(motion.yaw!) < 0.1)
motion.receive([32, 247, 22, 151, 236, 74, 231, 185, 252, 22])
precondition(abs(motion.yaw!) > 0.1)
for channels: UInt32 in [1, 2] {
  let room = Room()
  let source = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: channels)!
  let stereo = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
  room.configure(source)
  room.aim(70)
  let buffer = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: 8192)!
  buffer.frameLength = 8192
  for c in 0..<Int(channels) {
    for i in 0..<8192 { buffer.floatChannelData![c][i] = sin(Float(i) * 0.3) * 0.1 }
  }
  let out = AVAudioPCMBuffer(pcmFormat: stereo, frameCapacity: 8192)!
  try room.engine.enableManualRenderingMode(.offline, format: stereo, maximumFrameCount: 8192)
  room.player.scheduleBuffer(buffer)
  try room.engine.start()
  room.player.play()
  let result = try room.engine.renderOffline(8192, to: out)
  precondition(result == .success)
  let energy = [0, 1].map { c in
    (2048..<8192).reduce(Float(0)) { $0 + abs(out.floatChannelData![c][$1]) }
  }
  print(channels, energy)
  precondition(energy.min()! > 0 && abs(energy[0] - energy[1]) > 1)
  room.stop()
}
