import AppKit
import Foundation

let output = CommandLine.arguments[1]
let size = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let bounds = NSRect(x: 0, y: 0, width: size, height: size)
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.04, green: 0.34, blue: 0.82, alpha: 1),
    NSColor(calibratedRed: 0.02, green: 0.68, blue: 0.91, alpha: 1)
])!
gradient.draw(in: bounds, angle: -45)

let glow = NSBezierPath(ovalIn: NSRect(x: 105, y: 105, width: 814, height: 814))
NSColor.white.withAlphaComponent(0.10).setFill()
glow.fill()

let plane = NSBezierPath()
plane.move(to: NSPoint(x: 220, y: 535))
plane.line(to: NSPoint(x: 795, y: 760))
plane.line(to: NSPoint(x: 650, y: 265))
plane.close()
NSColor.white.setFill()
plane.fill()

let cut = NSBezierPath()
cut.move(to: NSPoint(x: 220, y: 535))
cut.line(to: NSPoint(x: 795, y: 760))
cut.line(to: NSPoint(x: 485, y: 465))
cut.close()
NSColor(calibratedRed: 0.60, green: 0.88, blue: 1.0, alpha: 1).setFill()
cut.fill()

let tail = NSBezierPath()
tail.move(to: NSPoint(x: 485, y: 465))
tail.line(to: NSPoint(x: 650, y: 265))
tail.line(to: NSPoint(x: 560, y: 555))
tail.close()
NSColor(calibratedRed: 0.18, green: 0.57, blue: 0.94, alpha: 1).setFill()
tail.fill()

let sparkle = NSBezierPath()
sparkle.move(to: NSPoint(x: 790, y: 850))
sparkle.line(to: NSPoint(x: 810, y: 900))
sparkle.line(to: NSPoint(x: 860, y: 920))
sparkle.line(to: NSPoint(x: 810, y: 940))
sparkle.line(to: NSPoint(x: 790, y: 990))
sparkle.line(to: NSPoint(x: 770, y: 940))
sparkle.line(to: NSPoint(x: 720, y: 920))
sparkle.line(to: NSPoint(x: 770, y: 900))
sparkle.close()
NSColor.white.setFill()
sparkle.fill()

image.unlockFocus()
let tiff = image.tiffRepresentation!
let bitmap = NSBitmapImageRep(data: tiff)!
let png = bitmap.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: output))
