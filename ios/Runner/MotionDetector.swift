import CoreImage
import CoreVideo
import Foundation
import ImageIO

/// Finds out whether something moved in the image (Watch mode).
///
/// A line-by-line port of the Android `MotionDetector.kt`, with the same
/// numbers, so both phones behave the same. In short: each analysed image
/// (2 per second) is shrunk to a 64×48 grid of brightness cells, compared
/// with a slowly updated *reference* (the scene without the visitor); the
/// share of changed cells is the level. The wind filter ignores cells that
/// keep flickering and keeps only the biggest group of touching changed
/// cells. See docs/architecture.md, section 21.2, for the whole story.
///
/// Only used from the recorder's capture queue (not thread-safe on its own).
final class MotionDetector {
  static let W = 64
  static let H = 48

  /// 0 = low, 1 = medium, 2 = high.
  var sensitivity = 1

  /// Watched area in the upright image: left, top, right, bottom (0..1).
  /// Nil = the whole image.
  var zone: [Float]?

  /// Ignore flickering and scattered changes (wind in leaves, grass).
  var ignoreWind = true

  private var reference: [Float]?
  private var inARow = 0
  private var detected = false
  private var wasChanged = [Bool](repeating: false, count: W * H)
  private var flicker = [Float](repeating: 0, count: W * H)

  struct Result {
    /// Share of the watched area that changed (0..1), after the wind filter.
    let level: Float
    /// Same, without the wind filter.
    let raw: Float
    /// Most of the image changed at once (light): the reference was reset.
    let lighting: Bool
    let threshold: Float
    let detected: Bool
    /// Motion just started (first confirmed analysis).
    let started: Bool
  }

  // Same values as the Android version.
  private static let pixelThresholds: [Float] = [30, 22, 15]
  private static let areaThresholds: [Float] = [0.02, 0.01, 0.004]
  private static let lightingChange: Float = 0.5
  private static let flickerFade: Float = 0.98
  private static let flickerLimit: Float = 4
  private static let fastBlend: Float = 0.1
  private static let slowBlend: Float = 0.002

  /// Analyses one camera image (its luminance plane). [rotation]: degrees
  /// to turn the image clockwise to see it upright; [mirrored]: front camera.
  func analyse(_ buffer: CVPixelBuffer, rotation: Int, mirrored: Bool) -> Result {
    return analyseGrid(MotionDetector.grid(buffer), rotation: rotation, mirrored: mirrored)
  }

  func analyseGrid(_ grid: [Float], rotation: Int, mirrored: Bool) -> Result {
    let W = MotionDetector.W
    let H = MotionDetector.H
    let s = max(0, min(2, sensitivity))
    let pixelThreshold = MotionDetector.pixelThresholds[s]
    let areaThreshold = MotionDetector.areaThresholds[s]
    let mask = self.mask(rotation: rotation, mirrored: mirrored)

    guard var ref = reference else {
      reference = grid
      return Result(level: 0, raw: 0, lighting: false, threshold: areaThreshold,
                    detected: false, started: false)
    }
    var watched = 0
    var changed = 0
    var isChanged = [Bool](repeating: false, count: grid.count)
    for i in 0..<grid.count {
      let inside = mask == nil || mask![i]
      if abs(grid[i] - ref[i]) > pixelThreshold {
        isChanged[i] = true
        if inside { changed += 1 }
      }
      if inside { watched += 1 }
    }
    let raw: Float = watched == 0 ? 0 : Float(changed) / Float(watched)

    if raw > MotionDetector.lightingChange {
      // Most of the image changed at once: light, not a visitor.
      reference = grid
      inARow = 0
      detected = false
      wasChanged = [Bool](repeating: false, count: W * H)
      return Result(level: raw, raw: raw, lighting: true, threshold: areaThreshold,
                    detected: false, started: false)
    }

    // Flicker score: +1 at each flip, fades 2 % per analysis.
    for i in 0..<grid.count {
      flicker[i] *= MotionDetector.flickerFade
      if isChanged[i] != wasChanged[i] { flicker[i] += 1 }
    }
    wasChanged = isChanged

    let level: Float
    if !ignoreWind || watched == 0 {
      level = raw
    } else {
      var counted = [Bool](repeating: false, count: grid.count)
      for i in 0..<grid.count {
        counted[i] = isChanged[i] && (mask == nil || mask![i])
          && flicker[i] < MotionDetector.flickerLimit
      }
      level = Float(MotionDetector.biggestGroup(counted)) / Float(watched)
    }

    // Follow slow changes of the scene.
    for i in 0..<grid.count {
      let a = isChanged[i] ? MotionDetector.slowBlend : MotionDetector.fastBlend
      ref[i] += (grid[i] - ref[i]) * a
    }
    reference = ref

    inARow = level >= areaThreshold ? inARow + 1 : 0
    let was = detected
    detected = inARow >= 2
    return Result(level: level, raw: raw, lighting: false, threshold: areaThreshold,
                  detected: detected, started: detected && !was)
  }

  /// Forget the reference (camera restarted, zoom changed…).
  func reset() {
    reference = nil
    inARow = 0
    detected = false
    wasChanged = [Bool](repeating: false, count: MotionDetector.W * MotionDetector.H)
    flicker = [Float](repeating: 0, count: MotionDetector.W * MotionDetector.H)
  }

  /// Size of the biggest group of touching cells (diagonals included).
  private static func biggestGroup(_ cells: [Bool]) -> Int {
    var seen = [Bool](repeating: false, count: cells.count)
    var stack = [Int]()
    stack.reserveCapacity(cells.count)
    var best = 0
    for start in 0..<cells.count where cells[start] && !seen[start] {
      var size = 0
      stack.append(start)
      seen[start] = true
      while let i = stack.popLast() {
        size += 1
        let cx = i % W
        let cy = i / W
        for dy in -1...1 {
          let y = cy + dy
          if y < 0 || y >= H { continue }
          for dx in -1...1 {
            let x = cx + dx
            if x < 0 || x >= W { continue }
            let j = y * W + x
            if cells[j] && !seen[j] {
              seen[j] = true
              stack.append(j)
            }
          }
        }
      }
      best = max(best, size)
    }
    return best
  }

  /// Average brightness of each cell, from the luminance (Y) plane.
  private static func grid(_ buffer: CVPixelBuffer) -> [Float] {
    var sums = [Float](repeating: 0, count: W * H)
    var counts = [Int](repeating: 0, count: W * H)
    CVPixelBufferLockBaseAddress(buffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    let planar = CVPixelBufferIsPlanar(buffer)
    guard let base = planar
      ? CVPixelBufferGetBaseAddressOfPlane(buffer, 0)
      : CVPixelBufferGetBaseAddress(buffer)
    else { return sums }
    let w = planar ? CVPixelBufferGetWidthOfPlane(buffer, 0) : CVPixelBufferGetWidth(buffer)
    let h = planar ? CVPixelBufferGetHeightOfPlane(buffer, 0) : CVPixelBufferGetHeight(buffer)
    let rowBytes = planar
      ? CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
      : CVPixelBufferGetBytesPerRow(buffer)
    let pixels = base.assumingMemoryBound(to: UInt8.self)
    // The image is bigger than on Android (the recorded one, not a small
    // copy): every 4th pixel and row is plenty for an average.
    let step = 4
    var y = 0
    while y < h {
      let cy = y * H / h
      let row = pixels + y * rowBytes
      var x = 0
      while x < w {
        let cell = cy * W + x * W / w
        sums[cell] += Float(row[x])
        counts[cell] += 1
        x += step
      }
      y += step
    }
    for i in 0..<sums.count where counts[i] > 0 {
      sums[i] /= Float(counts[i])
    }
    return sums
  }

  /// Which cells are inside the watched zone (nil = all).
  private func mask(rotation: Int, mirrored: Bool) -> [Bool]? {
    guard let z = zone, z.count == 4 else { return nil }
    let W = MotionDetector.W
    let H = MotionDetector.H
    var mask = [Bool](repeating: false, count: W * H)
    let r = ((rotation % 360) + 360) % 360
    for cy in 0..<H {
      for cx in 0..<W {
        // Cell centre in the camera image, 0..1.
        let x = (Float(cx) + 0.5) / Float(W)
        let y = (Float(cy) + 0.5) / Float(H)
        // Same point in the upright image the user sees.
        var u: Float
        let v: Float
        switch r {
        case 90: (u, v) = (1 - y, x)
        case 180: (u, v) = (1 - x, 1 - y)
        case 270: (u, v) = (y, 1 - x)
        default: (u, v) = (x, y)
        }
        if mirrored { u = 1 - u }
        mask[cy * W + cx] = u >= z[0] && u <= z[2] && v >= z[1] && v <= z[3]
      }
    }
    return mask
  }

  private static let ciContext = CIContext()

  /// A small upright JPEG of the image (at most 320 pixels wide): the
  /// thumbnail of a detection.
  static func thumbnail(_ buffer: CVPixelBuffer, rotation: Int) -> Data? {
    let orientation: CGImagePropertyOrientation
    switch ((rotation % 360) + 360) % 360 {
    case 90: orientation = .right
    case 180: orientation = .down
    case 270: orientation = .left
    default: orientation = .up
    }
    var image = CIImage(cvPixelBuffer: buffer).oriented(orientation)
    let scale = min(1, 320 / image.extent.width)
    image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    return ciContext.jpegRepresentation(
      of: image, colorSpace: space,
      options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.8])
  }
}
