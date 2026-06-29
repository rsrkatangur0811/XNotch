import AppKit
import CoreGraphics

// MARK: - Quadrant Colors

struct QuadrantColors: Equatable {
    let topLeading: NSColor
    let topTrailing: NSColor
    let bottomLeading: NSColor
    let bottomTrailing: NSColor

    static let clear = QuadrantColors(
        topLeading: .clear,
        topTrailing: .clear,
        bottomLeading: .clear,
        bottomTrailing: .clear
    )
}

// MARK: - Color Palette Extractor

enum ColorPaletteExtractor {

    /// Extracts `count` dominant colors from the image using simplified k-means clustering.
    /// Runs on a background queue; delivers results on the main queue.
    static func dominantPalette(
        from image: NSImage,
        count: Int = 3,
        completion: @escaping ([NSColor]) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let pixels = downsampledPixels(from: image, targetSize: 40) else {
                DispatchQueue.main.async { completion([]) }
                return
            }

            let clusters = kMeans(pixels: pixels, k: count, iterations: 6)

            // Sort by dominance (pixel count), most dominant first
            let sorted = clusters.sorted { $0.count > $1.count }
            let colors = sorted.map { cluster -> NSColor in
                boostedColor(r: cluster.r, g: cluster.g, b: cluster.b)
            }

            DispatchQueue.main.async { completion(colors) }
        }
    }

    /// Extracts average colors from each quadrant of the image.
    /// Runs on a background queue; delivers results on the main queue.
    static func quadrantColors(
        from image: NSImage,
        completion: @escaping (QuadrantColors) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                DispatchQueue.main.async { completion(.clear) }
                return
            }

            let width = cgImage.width
            let height = cgImage.height
            guard width > 0, height > 0,
                  let context = CGContext(
                    data: nil,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ),
                  let data = {
                      context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
                      return context.data
                  }()
            else {
                DispatchQueue.main.async { completion(.clear) }
                return
            }

            let pointer = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
            let midX = width / 2
            let midY = height / 2

            let tl = averageColorInRegion(pointer: pointer, width: width, x0: 0, y0: 0, x1: midX, y1: midY)
            let tr = averageColorInRegion(pointer: pointer, width: width, x0: midX, y0: 0, x1: width, y1: midY)
            let bl = averageColorInRegion(pointer: pointer, width: width, x0: 0, y0: midY, x1: midX, y1: height)
            let br = averageColorInRegion(pointer: pointer, width: width, x0: midX, y0: midY, x1: width, y1: height)

            let result = QuadrantColors(
                topLeading: boostedColor(r: tl.r, g: tl.g, b: tl.b),
                topTrailing: boostedColor(r: tr.r, g: tr.g, b: tr.b),
                bottomLeading: boostedColor(r: bl.r, g: bl.g, b: bl.b),
                bottomTrailing: boostedColor(r: br.r, g: br.g, b: br.b)
            )

            DispatchQueue.main.async { completion(result) }
        }
    }

    // MARK: - K-Means Clustering

    private struct Cluster {
        var r: CGFloat
        var g: CGFloat
        var b: CGFloat
        var count: Int
    }

    private struct PixelRGB {
        let r: CGFloat
        let g: CGFloat
        let b: CGFloat
    }

    private static func kMeans(pixels: [PixelRGB], k: Int, iterations: Int) -> [Cluster] {
        guard !pixels.isEmpty, k > 0 else { return [] }

        // Initialize centroids by spreading evenly across the pixel array
        let step = max(1, pixels.count / k)
        var centroids: [(r: CGFloat, g: CGFloat, b: CGFloat)] = (0..<k).map { i in
            let pixel = pixels[min(i * step, pixels.count - 1)]
            return (pixel.r, pixel.g, pixel.b)
        }

        var assignments = [Int](repeating: 0, count: pixels.count)

        for _ in 0..<iterations {
            // Assign each pixel to nearest centroid
            for (i, pixel) in pixels.enumerated() {
                var bestDist = CGFloat.greatestFiniteMagnitude
                var bestIdx = 0
                for (j, c) in centroids.enumerated() {
                    let dr = pixel.r - c.r
                    let dg = pixel.g - c.g
                    let db = pixel.b - c.b
                    let dist = dr * dr + dg * dg + db * db
                    if dist < bestDist {
                        bestDist = dist
                        bestIdx = j
                    }
                }
                assignments[i] = bestIdx
            }

            // Recalculate centroids
            var sums = [(r: CGFloat, g: CGFloat, b: CGFloat, count: Int)](
                repeating: (0, 0, 0, 0), count: k
            )
            for (i, pixel) in pixels.enumerated() {
                let idx = assignments[i]
                sums[idx].r += pixel.r
                sums[idx].g += pixel.g
                sums[idx].b += pixel.b
                sums[idx].count += 1
            }

            for j in 0..<k {
                if sums[j].count > 0 {
                    let n = CGFloat(sums[j].count)
                    centroids[j] = (sums[j].r / n, sums[j].g / n, sums[j].b / n)
                }
            }
        }

        // Build final clusters with counts
        var clusters = centroids.map { Cluster(r: $0.r, g: $0.g, b: $0.b, count: 0) }
        for idx in assignments {
            clusters[idx].count += 1
        }

        return clusters
    }

    // MARK: - Downsampling

    private static func downsampledPixels(from image: NSImage, targetSize: Int) -> [PixelRGB]? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let size = targetSize
        guard let context = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        guard let data = context.data else { return nil }

        let pointer = data.bindMemory(to: UInt8.self, capacity: size * size * 4)
        let totalPixels = size * size
        var pixels = [PixelRGB]()
        pixels.reserveCapacity(totalPixels)

        for i in 0..<totalPixels {
            let offset = i * 4
            let r = CGFloat(pointer[offset]) / 255.0
            let g = CGFloat(pointer[offset + 1]) / 255.0
            let b = CGFloat(pointer[offset + 2]) / 255.0
            pixels.append(PixelRGB(r: r, g: g, b: b))
        }

        return pixels
    }

    // MARK: - Region Average

    private static func averageColorInRegion(
        pointer: UnsafePointer<UInt8>,
        width: Int,
        x0: Int, y0: Int,
        x1: Int, y1: Int
    ) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        var totalR: UInt64 = 0
        var totalG: UInt64 = 0
        var totalB: UInt64 = 0
        var count: UInt64 = 0

        for y in y0..<y1 {
            for x in x0..<x1 {
                let offset = (y * width + x) * 4
                totalR += UInt64(pointer[offset])
                totalG += UInt64(pointer[offset + 1])
                totalB += UInt64(pointer[offset + 2])
                count += 1
            }
        }

        guard count > 0 else { return (0, 0, 0) }
        return (
            CGFloat(totalR) / CGFloat(count) / 255.0,
            CGFloat(totalG) / CGFloat(count) / 255.0,
            CGFloat(totalB) / CGFloat(count) / 255.0
        )
    }

    // MARK: - Color Boosting

    /// Boosts saturation and brightness for visibility against dark backgrounds.
    private static func boostedColor(r: CGFloat, g: CGFloat, b: CGFloat) -> NSColor {
        let isNearBlack = r < 0.03 && g < 0.03 && b < 0.03
        if isNearBlack {
            return NSColor(white: 0.5, alpha: 1.0)
        }

        let base = NSColor(red: r, green: g, blue: b, alpha: 1.0)
        let rgb = base.usingColorSpace(.sRGB) ?? base
        var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
        rgb.getHue(&h, saturation: &s, brightness: &br, alpha: &a)

        return NSColor(
            hue: h,
            saturation: min(max(s * 1.2, 0.5), 1.0),
            brightness: min(max(br * 1.25, 0.65), 1.0),
            alpha: a
        )
    }
}
