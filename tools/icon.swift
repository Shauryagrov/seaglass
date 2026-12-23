// swift icon.swift photo.jpg out.png : a frosted pebble resting in shallow water
import AppKit
import CoreImage
let a = CommandLine.arguments, S: CGFloat = 1024
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let src = CIImage(contentsOf: URL(fileURLWithPath: a[1]))!, ci = CIContext()
let crop = CGRect(x: 620, y: 560, width: 560, height: 560)
let photo = src.cropped(to: crop)
let sharp = ci.createCGImage(photo, from: crop)!
let blur = ci.createCGImage(src.clampedToExtent().applyingGaussianBlur(sigma: 26).cropped(to: crop), from: crop)!
let box = CGRect(x: 100, y: 100, width: 824, height: 824)
ctx.addPath(CGPath(roundedRect: box, cornerWidth: 186, cornerHeight: 186, transform: nil)); ctx.clip()
ctx.interpolationQuality = .high
ctx.draw(sharp, in: box)
var s: UInt64 = 3
func rnd() -> CGFloat { s = (s &* 48271) % 2147483647; return CGFloat(s) / 2147483647 }
for _ in 0..<3 { _ = rnd() }
let n = 7
let pts = (0..<n).map { i -> CGPoint in let t = CGFloat(i)/CGFloat(n)*2*CGFloat.pi, k = 0.86+rnd()*0.14; return CGPoint(x: 512+cos(t)*330*k, y: 500+sin(t)*265*k) }
let p = CGMutablePath(); p.move(to: pts[0])
for i in 0..<n { let a = pts[(i+n-1)%n], b = pts[i], c = pts[(i+1)%n], d = pts[(i+2)%n]
  p.addCurve(to: c, control1: CGPoint(x: b.x+(c.x-a.x)/6, y: b.y+(c.y-a.y)/6), control2: CGPoint(x: c.x-(d.x-b.x)/6, y: c.y-(d.y-b.y)/6)) }
p.closeSubpath()
ctx.saveGState(); ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 50, color: CGColor(red: 0, green: 0.2, blue: 0.2, alpha: 0.55))
ctx.addPath(p); ctx.setFillColor(CGColor(red: 0.8, green: 0.95, blue: 0.9, alpha: 1)); ctx.fillPath(); ctx.restoreGState()
ctx.saveGState(); ctx.addPath(p); ctx.clip(); ctx.draw(blur, in: box.insetBy(dx: -40, dy: -40))
ctx.setFillColor(CGColor(red: 0.86, green: 1, blue: 0.95, alpha: 0.5)); ctx.fill(box)
let g = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 1, alpha: 0.75), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(g, start: CGPoint(x: 460, y: 770), end: CGPoint(x: 520, y: 470), options: [])
ctx.addPath(p); ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.9)); ctx.setLineWidth(12); ctx.strokePath(); ctx.restoreGState()
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
