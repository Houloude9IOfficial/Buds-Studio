import AppKit

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
  NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}
// Paired buds. Draw the logo at each destination scale for crisp small icons.
func mark(_ small: Bool) {
  for mirror in [false, true] {
    NSGraphicsContext.saveGraphicsState()
    let x = NSAffineTransform()
    x.translateX(by: 512, yBy: 512)
    if mirror { x.scaleX(by: -1, yBy: 1) }
    x.rotate(byDegrees: 13)
    x.concat()
    let outline = NSBezierPath()
    outline.move(to: NSPoint(x: -163, y: -249))
    outline.curve(
      to: NSPoint(x: -224, y: -188), controlPoint1: NSPoint(x: -197, y: -249),
      controlPoint2: NSPoint(x: -224, y: -221))
    outline.line(to: NSPoint(x: -224, y: 5))
    outline.curve(
      to: NSPoint(x: -310, y: 133), controlPoint1: NSPoint(x: -284, y: 32),
      controlPoint2: NSPoint(x: -310, y: 73))
    outline.curve(
      to: NSPoint(x: -167, y: 271), controlPoint1: NSPoint(x: -310, y: 216),
      controlPoint2: NSPoint(x: -246, y: 271))
    outline.curve(
      to: NSPoint(x: -101, y: 199), controlPoint1: NSPoint(x: -124, y: 271),
      controlPoint2: NSPoint(x: -101, y: 244))
    outline.line(to: NSPoint(x: -101, y: -188))
    outline.curve(
      to: NSPoint(x: -163, y: -249), controlPoint1: NSPoint(x: -101, y: -221),
      controlPoint2: NSPoint(x: -128, y: -249))
    outline.close()
    let shadow = NSShadow()
    shadow.shadowColor = rgb(5, 28, 155, 0.32)
    shadow.shadowBlurRadius = small ? 0 : 7
    shadow.shadowOffset = NSSize(width: 0, height: small ? 0 : -3)
    shadow.set()
    NSColor.white.setFill()
    outline.fill()
    NSShadow().set()
    NSGradient(starting: rgb(200, 233, 255), ending: .white)!.draw(in: outline, angle: 80)
    rgb(44, 100, 242).setFill()
    NSBezierPath(ovalIn: NSRect(x: -209, y: 106, width: 76, height: 76)).fill()
    if !small {
      rgb(102, 167, 246, 0.75).setFill()
      NSBezierPath(
        roundedRect: NSRect(x: -176, y: -190, width: 26, height: 90), xRadius: 13, yRadius: 13
      ).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
  }
}
let folder = CommandLine.arguments[1]
for n in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = n * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(pixels) / 1024)
    transform.concat()
    let square = NSBezierPath(
      roundedRect: NSRect(x: 96, y: 96, width: 832, height: 832), xRadius: 192, yRadius: 192)
    NSGradient(colors: [rgb(64, 218, 250), rgb(38, 118, 255), rgb(51, 58, 224)])!.draw(
      in: square, angle: -62)
    NSGraphicsContext.saveGraphicsState()
    square.addClip()
    NSGradient(starting: rgb(140, 90, 255, 0.74), ending: rgb(100, 50, 255, 0))!.draw(
      in: NSBezierPath(ovalIn: NSRect(x: 160, y: -600, width: 1400, height: 1400)),
      relativeCenterPosition: .zero)
    NSGraphicsContext.restoreGraphicsState()
    mark(pixels <= 48)
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "\(folder)/icon_\(n)x\(n)\(suffix).png"))
  }
}
