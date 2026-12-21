import AppKit
import CoreImage

let message = CommandLine.arguments[1]
let output = CommandLine.arguments[2]
let filter = CIFilter(name: "CIQRCodeGenerator")!
filter.setValue(Data(message.utf8), forKey: "inputMessage")
filter.setValue("M", forKey: "inputCorrectionLevel")
let image = filter.outputImage!
let size = Int(image.extent.width)
let border = 4
let width = size + 2 * border
var pixels = [UInt8](repeating: 255, count: size * size * 4)
let opaque = image.composited(over: CIImage(color: .white).cropped(to: image.extent))
pixels.withUnsafeMutableBytes { buffer in
    CIContext().render(opaque, toBitmap: buffer.baseAddress!, rowBytes: size * 4,
                       bounds: image.extent, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
}

let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * 10,
    pixelsHigh: width * 10, bitsPerSample: 8, samplesPerPixel: 1,
    hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: 0, bitsPerPixel: 0)!

for y in 0..<width {
    var line = ""
    for x in 0..<width {
        let inside = x >= border && x < size + border && y >= border && y < size + border
        let black = inside && pixels[((size - 1 - (y - border)) * size + x - border) * 4] < 128
        let value: UInt8 = black ? 0 : 255
        for dy in 0..<10 {
            for dx in 0..<10 {
                bitmap.bitmapData![(y * 10 + dy) * bitmap.bytesPerRow + x * 10 + dx] = value
            }
        }
        line += black ? "\u{001B}[40m  " : "\u{001B}[47m  "
    }
    print(line + "\u{001B}[0m")
}
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
