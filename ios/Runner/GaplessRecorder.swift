import AVFoundation
import Flutter
import UIKit

/// Gapless dashcam recorder for iPhone (Phase 4), the twin of the Android
/// `GaplessRecorder.kt`. It speaks the same language to Dart (see
/// lib/recording/native_capture.dart), so the Flutter side barely knows
/// which phone it runs on.
///
/// ```
/// camera ──> AVCaptureVideoDataOutput ──┬──> preview (Flutter texture)
///                                       ├──> motion detector (Watch mode)
///                                       └──> AVAssetWriter: seg_0.mp4 | seg_1.mp4 | …
/// microphone ──> AVCaptureAudioDataOutput ─┘ (same files)
/// ```
///
/// Every camera frame is written to exactly one file. When a file reaches
/// the segment length, the next frame starts a new AVAssetWriter; a new
/// writer always begins with a keyframe, so files can be cut on any frame:
/// no gap. The previous file stays open a moment for the sound recorded
/// before the cut, then is finished in the background and sent to Dart.
///
/// The images are turned to the phone's portrait orientation by the camera
/// connection (for both cameras, never mirrored), so the "sensor
/// orientation" reported to Dart is 0. Each file records how to turn it
/// upright for the screen rotation at its start (`transform`), and the
/// screen rotating starts a new file, as on Android.
///
/// iOS doesn't let apps use the camera in the background: when the app
/// leaves the screen, the camera pauses (a gap in the buffer) and starts
/// again by itself when it comes back.
///
/// Threads: setup on the main thread; camera, sound and files on [queue];
/// events to Flutter on the main thread.
final class GaplessRecorder: NSObject, FlutterTexture,
  AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate
{
  private let textures: FlutterTextureRegistry
  /// Sends an event to Flutter (called on the main thread).
  private let emit: ([String: Any]) -> Void
  private let queue = DispatchQueue(label: "GaplessRecorder")
  private let thumbnails = DispatchQueue(label: "GaplessRecorder.thumbnails", qos: .utility)
  private let session = AVCaptureSession()
  private let videoOutput = AVCaptureVideoDataOutput()
  private let audioOutput = AVCaptureAudioDataOutput()
  private var device: AVCaptureDevice?
  private var textureId: Int64 = -1

  // The latest image, for the preview (read by Flutter's raster thread).
  private let previewLock = NSLock()
  private var latest: CVPixelBuffer?

  // Settings of this recording.
  private var segmentLength = CMTime(value: 5, timescale: 1)
  private var bitRate = 4_000_000
  private var front = false
  private var withAudio = false
  private var zoomMin: CGFloat = 1
  private var zoomMax: CGFloat = 1

  // Starting: the reply waits for the first image (its real size).
  private var onReady: (([String: Any]) -> Void)?
  private var onStartError: ((String) -> Void)?
  private var readyInfo: [String: Any] = [:]

  // Files. Only touched on [queue].
  private struct Segment {
    let writer: AVAssetWriter
    let video: AVAssetWriterInput
    let audio: AVAssetWriterInput?
    let url: URL
    let start: CMTime
    /// Wall-clock time of [start], in ms since 1970.
    let startMs: Double
  }
  private var current: Segment?
  /// The previous file, still taking the sound recorded before [closingEnd].
  private var closing: Segment?
  private var closingEnd = CMTime.invalid
  private var lastVideoPts = CMTime.invalid
  private var frameDuration = CMTime(value: 1, timescale: 30)
  private var cutRequested = false
  private var stopped = false
  private var counter = 0
  private let runId = Int(Date().timeIntervalSince1970 * 1000)
  private var displayRotation = 0 // copy for [queue]

  // Links the camera clock to wall-clock time, so segment start times
  // follow each other exactly. Reset after a pause (app in background).
  private var anchorPts = CMTime.invalid
  private var anchorWallMs: Double = 0

  // Motion detection (Watch mode).
  private var motionOn = false
  private let detector = MotionDetector()
  private var lastAnalysis: CFTimeInterval = 0

  // Screen rotation, watched on the main thread.
  private var rotationTimer: Timer?
  private var lastRotation = 0

  private static var cleanedUp = false
  private let outputDir: URL = {
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    return caches.appendingPathComponent("segments", isDirectory: true)
  }()

  init(textures: FlutterTextureRegistry, emit: @escaping ([String: Any]) -> Void) {
    self.textures = textures
    self.emit = emit
    super.init()
  }

  /// Opens the camera and starts recording. Call on the main thread.
  func start(
    segmentLengthMs: Int,
    facing: String,
    withAudio: Bool,
    lines: Int,
    motion: Bool,
    sensitivity: Int,
    zone: [Float]?,
    ignoreWind: Bool,
    onReady: @escaping ([String: Any]) -> Void,
    onError: @escaping (String) -> Void
  ) {
    segmentLength = CMTime(value: CMTimeValue(segmentLengthMs), timescale: 1000)
    self.onReady = onReady
    onStartError = onError
    var configuring = false
    do {
      try prepareFolder()
      let position: AVCaptureDevice.Position = facing == "front" ? .front : .back
      func camera(_ p: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: p)
      }
      guard let device = camera(position) ?? camera(.back) ?? camera(.front) else {
        throw RecorderError("No camera found on this device.")
      }
      self.device = device
      front = device.position == .front
      let facings = [camera(.back) != nil ? "back" : nil, camera(.front) != nil ? "front" : nil]
        .compactMap { $0 }

      session.beginConfiguration()
      configuring = true
      let preset: AVCaptureSession.Preset = lines >= 1080 ? .hd1920x1080 : .hd1280x720
      if session.canSetSessionPreset(preset) {
        session.sessionPreset = preset
      } else if session.canSetSessionPreset(.hd1280x720) {
        session.sessionPreset = .hd1280x720
      } else {
        session.sessionPreset = .high
      }
      bitRate = session.sessionPreset == .hd1920x1080 ? 8_000_000 : 4_000_000

      let input = try AVCaptureDeviceInput(device: device)
      guard session.canAddInput(input) else { throw RecorderError("Could not use the camera.") }
      session.addInput(input)

      // YUV (like the camera plugin): drawn by Flutter, encoded as is, and
      // its first plane is the brightness the motion detector needs.
      videoOutput.videoSettings = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
      ]
      videoOutput.alwaysDiscardsLateVideoFrames = true
      videoOutput.setSampleBufferDelegate(self, queue: queue)
      guard session.canAddOutput(videoOutput) else {
        throw RecorderError("Could not configure the camera.")
      }
      session.addOutput(videoOutput)
      if let connection = videoOutput.connection(with: .video) {
        if connection.isVideoOrientationSupported { connection.videoOrientation = .portrait }
        if connection.isVideoMirroringSupported {
          connection.automaticallyAdjustsVideoMirroring = false
          connection.isVideoMirrored = false
        }
      }

      // Sound: the microphone may be missing or refused; then images only.
      var audio = false
      if withAudio, let mic = AVCaptureDevice.default(for: .audio),
        let micInput = try? AVCaptureDeviceInput(device: mic),
        session.canAddInput(micInput)
      {
        session.addInput(micInput)
        audioOutput.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(audioOutput) {
          session.addOutput(audioOutput)
          audio = true
        } else {
          session.removeInput(micInput)
        }
      }
      self.withAudio = audio
      session.commitConfiguration()
      configuring = false

      zoomMin = device.minAvailableVideoZoomFactor
      zoomMax = min(device.maxAvailableVideoZoomFactor, 10)

      motionOn = motion
      detector.sensitivity = sensitivity
      detector.zone = zone
      detector.ignoreWind = ignoreWind
      detector.reset()

      textureId = textures.register(self)
      lastRotation = GaplessRecorder.currentDisplayRotation()
      displayRotation = lastRotation
      readyInfo = [
        "textureId": textureId,
        "sensorOrientation": 0,
        "handlesRotation": false,
        "displayRotation": lastRotation,
        "facing": front ? "front" : "back",
        "facings": facings,
        "audio": audio,
        "zoomMin": Double(zoomMin),
        "zoomMax": Double(zoomMax),
        "motion": motion,
      ]

      let center = NotificationCenter.default
      center.addObserver(
        self, selector: #selector(runtimeError(_:)),
        name: .AVCaptureSessionRuntimeError, object: session)
      rotationTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) {
        [weak self] _ in self?.checkRotation()
      }

      queue.async {
        self.session.startRunning()
        // No image within 5 seconds: something is wrong.
        self.queue.asyncAfter(deadline: .now() + 5) {
          if self.onReady != nil { self.reportStartError("The camera sent no image.") }
        }
      }
    } catch {
      if configuring { session.commitConfiguration() }
      reportStartError((error as? RecorderError)?.message ?? error.localizedDescription)
    }
  }

  /// Changes the motion settings while recording.
  func setMotionConfig(sensitivity: Int, zone: [Float]?, ignoreWind: Bool) {
    queue.async {
      self.detector.sensitivity = sensitivity
      self.detector.ignoreWind = ignoreWind
      if self.detector.zone != zone {
        self.detector.zone = zone
        self.detector.reset()
      }
    }
  }

  /// Changes the zoom while recording (clamped to what the camera can do).
  func setZoom(_ value: Double) {
    queue.async {
      guard let device = self.device else { return }
      do {
        try device.lockForConfiguration()
        device.videoZoomFactor = max(self.zoomMin, min(self.zoomMax, CGFloat(value)))
        device.unlockForConfiguration()
        self.detector.reset() // the scene changed
      } catch {
        self.report("Could not zoom: \(error.localizedDescription)")
      }
    }
  }

  /// Stops everything; the last, shorter segment is still delivered before
  /// [done] is called (on the main thread).
  func stop(done: @escaping () -> Void) {
    rotationTimer?.invalidate()
    rotationTimer = nil
    NotificationCenter.default.removeObserver(self)
    queue.async {
      self.stopped = true
      self.session.stopRunning()
      // Finish both files (the one waiting for sound, and the current
      // one) and wait for them, so Dart gets the last segment before the
      // reply to "stop".
      let finished = DispatchGroup()
      if let c = self.closing {
        self.closing = nil
        finished.enter()
        self.finish(c, end: self.closingEnd) { finished.leave() }
      }
      if let c = self.current, self.lastVideoPts.isValid {
        self.current = nil
        finished.enter()
        self.finish(c, end: self.lastVideoPts + self.frameDuration) { finished.leave() }
      }
      finished.notify(queue: .main) {
        if self.textureId >= 0 { self.textures.unregisterTexture(self.textureId) }
        self.textureId = -1
        done()
      }
    }
  }

  // MARK: - Camera and microphone (on [queue])

  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    if stopped { return }
    if output === videoOutput {
      onVideo(sampleBuffer)
    } else {
      onAudio(sampleBuffer)
    }
  }

  private func onVideo(_ sample: CMSampleBuffer) {
    guard let image = CMSampleBufferGetImageBuffer(sample) else { return }
    let pts = CMSampleBufferGetPresentationTimeStamp(sample)

    previewLock.lock()
    latest = image
    previewLock.unlock()
    if textureId >= 0 { textures.textureFrameAvailable(textureId) }

    if let ready = onReady {
      onReady = nil
      onStartError = nil
      var info = readyInfo
      info["width"] = CVPixelBufferGetWidth(image)
      info["height"] = CVPixelBufferGetHeight(image)
      let reply = info
      DispatchQueue.main.async { ready(reply) }
    }

    if lastVideoPts.isValid {
      let step = pts - lastVideoPts
      if step > .zero && step < CMTime(value: 1, timescale: 5) { frameDuration = step }
    }
    // Cut: segment long enough, screen rotated, or a pause (the app was
    // in the background: the file must not span the missing time).
    if current != nil {
      let paused = lastVideoPts.isValid && pts - lastVideoPts > CMTime(value: 1, timescale: 1)
      if paused {
        close(end: lastVideoPts + frameDuration)
        anchorPts = .invalid
      } else if pts - current!.start >= segmentLength || cutRequested {
        close(end: pts)
      }
    }
    if current == nil {
      if !anchorPts.isValid {
        anchorPts = pts
        anchorWallMs = Date().timeIntervalSince1970 * 1000
      }
      do {
        try open(at: pts, image: image)
      } catch {
        report("Could not start a video file: \(error.localizedDescription)")
        return
      }
    }
    lastVideoPts = pts
    if let c = current, c.video.isReadyForMoreMediaData {
      c.video.append(sample)
    }
    // Sound stuck (or none): don't keep the previous file open forever.
    if let c = closing, pts - closingEnd > CMTime(value: 1, timescale: 1) {
      closing = nil
      finish(c, end: closingEnd)
    }

    if motionOn {
      let now = CACurrentMediaTime()
      if now - lastAnalysis >= GaplessRecorder.analysisInterval {
        lastAnalysis = now
        analyse(image)
      }
    }
  }

  private func onAudio(_ sample: CMSampleBuffer) {
    let pts = CMSampleBufferGetPresentationTimeStamp(sample)
    if let c = closing {
      if pts < closingEnd {
        if let a = c.audio, a.isReadyForMoreMediaData { a.append(sample) }
        return
      }
      // The sound has passed the cut: the previous file is complete.
      closing = nil
      finish(c, end: closingEnd)
    }
    guard let c = current, let a = c.audio, pts >= c.start else { return }
    if a.isReadyForMoreMediaData { a.append(sample) }
  }

  private func analyse(_ image: CVPixelBuffer) {
    let rotation = videoRotation()
    let result = detector.analyse(image, rotation: rotation, mirrored: front)
    let event: [String: Any] = [
      "type": "motion",
      "level": Double(result.level),
      "raw": Double(result.raw),
      "lighting": result.lighting,
      "threshold": Double(result.threshold),
      "detected": result.detected,
    ]
    if result.started {
      // The thumbnail takes a moment: not on the camera queue.
      thumbnails.async {
        var withPicture = event
        if let jpeg = MotionDetector.thumbnail(image, rotation: rotation) {
          withPicture["jpeg"] = FlutterStandardTypedData(bytes: jpeg)
        }
        self.send(withPicture)
      }
    } else {
      send(event)
    }
  }

  // MARK: - Files (on [queue])

  private func open(at pts: CMTime, image: CVPixelBuffer) throws {
    let url = outputDir.appendingPathComponent("seg_\(runId)_\(counter).mp4")
    counter += 1
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let video = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: CVPixelBufferGetWidth(image),
        AVVideoHeightKey: CVPixelBufferGetHeight(image),
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: bitRate,
          AVVideoMaxKeyFrameIntervalKey: 30, // a keyframe every second
          AVVideoExpectedSourceFrameRateKey: 30,
        ],
      ])
    video.expectsMediaDataInRealTime = true
    // Tells players how to turn the video to show it upright.
    video.transform = CGAffineTransform(rotationAngle: CGFloat(videoRotation()) * .pi / 180)
    guard writer.canAdd(video) else { throw RecorderError("Could not add the video track.") }
    writer.add(video)
    var audio: AVAssetWriterInput?
    if withAudio,
      let settings = audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mp4)
        as? [String: Any]
    {
      let a = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
      a.expectsMediaDataInRealTime = true
      if writer.canAdd(a) {
        writer.add(a)
        audio = a
      }
    }
    guard writer.startWriting() else {
      throw writer.error ?? RecorderError("Could not write the video file.")
    }
    writer.startSession(atSourceTime: pts)
    current = Segment(
      writer: writer, video: video, audio: audio, url: url, start: pts,
      startMs: anchorWallMs + (pts - anchorPts).seconds * 1000)
    cutRequested = false
  }

  /// Ends the current file at [end]; with sound, it waits for the sound
  /// recorded before [end] (see [onAudio]).
  private func close(end: CMTime) {
    guard let c = current else { return }
    current = nil
    if let previous = closing {
      closing = nil
      finish(previous, end: closingEnd)
    }
    if c.audio != nil && !stopped {
      closing = c
      closingEnd = end
    } else {
      finish(c, end: end)
    }
  }

  private func finish(_ s: Segment, end: CMTime, then: (() -> Void)? = nil) {
    s.video.markAsFinished()
    s.audio?.markAsFinished()
    s.writer.endSession(atSourceTime: end)
    let durationMs = (end - s.start).seconds * 1000
    s.writer.finishWriting {
      if s.writer.status == .completed && durationMs > 0 {
        self.send([
          "type": "segment",
          "path": s.url.path,
          "startMs": Int(s.startMs),
          "durationMs": Int(durationMs),
        ])
      } else {
        try? FileManager.default.removeItem(at: s.url)
      }
      then?()
    }
  }

  // MARK: - Rotation

  /// Degrees to turn the (portrait) image clockwise to see it upright,
  /// like `videoRotation()` on Android with a sensor orientation of 0.
  private func videoRotation() -> Int {
    front ? displayRotation % 360 : (360 - displayRotation) % 360
  }

  /// Screen rotation like Android's: 90 = turned counter-clockwise (home
  /// button / bottom edge on the right).
  static func currentDisplayRotation() -> Int {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
      ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    switch scene?.interfaceOrientation ?? .portrait {
    case .landscapeRight: return 90
    case .portraitUpsideDown: return 180
    case .landscapeLeft: return 270
    default: return 0
    }
  }

  /// The screen rotated: Flutter must turn the preview, and the next file
  /// starts with the new orientation.
  private func checkRotation() {
    let r = GaplessRecorder.currentDisplayRotation()
    if r == lastRotation { return }
    lastRotation = r
    emit(["type": "rotation", "degrees": r])
    queue.async {
      self.displayRotation = r
      self.cutRequested = true
    }
  }

  // MARK: - Preview (FlutterTexture)

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    previewLock.lock()
    defer { previewLock.unlock() }
    guard let image = latest else { return nil }
    return Unmanaged.passRetained(image)
  }

  // MARK: - Helpers

  @objc private func runtimeError(_ note: Notification) {
    let error = note.userInfo?[AVCaptureSessionErrorKey] as? AVError
    if error?.code == .mediaServicesWereReset {
      // The system's media services restarted: just start again.
      queue.async { if !self.stopped { self.session.startRunning() } }
      return
    }
    report("Camera error: \(error?.localizedDescription ?? "unknown")")
  }

  private func prepareFolder() throws {
    let fm = FileManager.default
    try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)
    if !GaplessRecorder.cleanedUp {
      // Leftovers of a previous run of the app. Only once: when recording
      // restarts (camera switched…), the buffer still uses the files.
      for f in (try? fm.contentsOfDirectory(at: outputDir, includingPropertiesForKeys: nil)) ?? [] {
        try? fm.removeItem(at: f)
      }
      GaplessRecorder.cleanedUp = true
    }
  }

  private func reportStartError(_ message: String) {
    let failed = onStartError
    onStartError = nil
    onReady = nil
    DispatchQueue.main.async {
      if let failed = failed { failed(message) } else { self.emit(["type": "error", "message": message]) }
    }
  }

  private func report(_ message: String) {
    if onStartError != nil {
      reportStartError(message)
    } else {
      send(["type": "error", "message": message])
    }
  }

  private func send(_ event: [String: Any]) {
    DispatchQueue.main.async { self.emit(event) }
  }

  /// Motion analysis: 2 images per second.
  private static let analysisInterval: CFTimeInterval = 0.5
}

struct RecorderError: Error {
  let message: String
  init(_ message: String) { self.message = message }
}
