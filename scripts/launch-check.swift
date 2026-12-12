import CoreGraphics
import Foundation
import ImageIO

let mode = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""

if mode == "windows" {
    let pid = Int32(CommandLine.arguments[2]) ?? 0
    let info = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    func number(_ row: [String: Any], _ key: CFString) -> Double? {
        if let value = row[key as String] as? Double { return value }
        if let value = row[key as String] as? Int { return Double(value) }
        if let value = row[key as String] as? NSNumber { return value.doubleValue }
        return nil
    }
    let visible = info.filter { row in
        let owner = Int32(number(row, kCGWindowOwnerPID) ?? -1)
        let layer = number(row, kCGWindowLayer) ?? -1
        let onscreen = number(row, kCGWindowIsOnscreen) ?? 0
        let alpha = number(row, kCGWindowAlpha) ?? 0
        return owner == pid && layer == 0 && onscreen != 0 && alpha > 0
    }
    print("visible-layer0 \(visible.count)")
    guard visible.count == 1, let windowID = number(visible[0], kCGWindowNumber) else {
        fputs("expected exactly one visible layer-0 window, found \(visible.count)\n", stderr)
        exit(1)
    }
    print("window-id \(Int(windowID))")
    exit(0)
}

if mode == "image" {
    let url = URL(fileURLWithPath: CommandLine.arguments[2])
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        fputs("could not read the screenshot\n", stderr)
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
    let drew = data.withUnsafeMutableBytes { raw -> Bool in
        guard let context = CGContext(
            data: raw.baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
    guard drew else {
        fputs("could not sample the screenshot\n", stderr)
        exit(1)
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
    print("launch check passed \(url.path)")
    exit(0)
}

fputs("usage: launch-check windows PID | image PATH\n", stderr)
exit(2)
