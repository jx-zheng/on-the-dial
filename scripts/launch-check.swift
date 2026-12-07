import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let pid = Int32(CommandLine.arguments[1]) ?? 0
let outPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "/tmp/release-launch.png"

let info = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
func number(_ row: [String: Any], _ key: CFString) -> Double? {
    if let value = row[key as String] as? Double { return value }
    if let value = row[key as String] as? Int { return Double(value) }
    if let value = row[key as String] as? NSNumber { return value.doubleValue }
    return nil
}
func owner(_ row: [String: Any]) -> Int32 {
    Int32(number(row, kCGWindowOwnerPID) ?? -1)
}

let owned = info.filter { owner($0) == pid }
let visible = owned.filter { row in
    let layer = number(row, kCGWindowLayer) ?? -1
    let onscreen = number(row, kCGWindowIsOnscreen) ?? 0
    let alpha = number(row, kCGWindowAlpha) ?? 0
    return layer == 0 && onscreen != 0 && alpha > 0
}

print("owned \(owned.count) visible-layer0 \(visible.count)")
guard visible.count == 1, let window = visible.first, let windowID = number(window, kCGWindowNumber) else {
    fputs("expected exactly one visible layer-0 window, found \(visible.count)\n", stderr)
    exit(1)
}

guard let image = CGWindowListCreateImage(
    .null,
    .optionIncludingWindow,
    CGWindowID(windowID),
    [.boundsIgnoreFraming, .bestResolution]
) else {
    fputs("could not read the window image\n", stderr)
    exit(1)
}

let width = image.width
let height = image.height
guard width > 20, height > 20 else {
    fputs("window image is too small\n", stderr)
    exit(1)
}
let bytes = width * height * 4
var data = Data(count: bytes)
data.withUnsafeMutableBytes { raw in
    if let context = CGContext(
        data: raw.baseAddress,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) {
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
}
var counts: [UInt32: Int] = [:]
var total = 0
data.withUnsafeBytes { raw in
    let pixels = raw.bindMemory(to: UInt8.self)
    var index = 0
    while index + 3 < pixels.count {
        let key = UInt32(pixels[index]) << 16 | UInt32(pixels[index + 1]) << 8 | UInt32(pixels[index + 2])
        counts[key, default: 0] += 1
        total += 1
        index += 4
    }
}
let top = counts.values.max() ?? 0
let share = total == 0 ? 1.0 : Double(top) / Double(total)
print(String(format: "window %dx%d dominant-color %.3f", width, height, share))
if share > 0.98 {
    fputs("window looks blank\n", stderr)
    exit(1)
}

let url = URL(fileURLWithPath: outPath)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fputs("could not write the screenshot\n", stderr)
    exit(1)
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else {
    fputs("could not save the screenshot\n", stderr)
    exit(1)
}
print("launch check passed \(outPath)")
