import AVFoundation
import Photos

/// Joins a clip's segment files into one video and saves it to Photos
/// (the iPhone twin of Android's `ClipExporter.kt`).
///
/// The segments are laid end to end in an AVMutableComposition, trimmed to
/// the clip's start and end, then copied without re-encoding
/// ("passthrough": fast, no quality lost) into a temporary MP4 that is
/// handed to the Photos library.
enum ClipExporter {
  struct Part {
    let path: String
    let startMs: Int64
  }

  static func export(
    parts: [Part], fromMs: Int64, toMs: Int64,
    completion: @escaping (Result<String, Error>) -> Void
  ) {
    do {
      let composition = AVMutableComposition()
      guard
        let videoTrack = composition.addMutableTrack(
          withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
      else { throw RecorderError("Could not create the video.") }
      var audioTrack: AVMutableCompositionTrack?
      var cursor = CMTime.zero
      var oriented = false

      for part in parts.sorted(by: { $0.startMs < $1.startMs }) {
        let asset = AVURLAsset(url: URL(fileURLWithPath: part.path))
        guard let sourceVideo = asset.tracks(withMediaType: .video).first else { continue }
        let duration = asset.duration
        // The part of this file inside the clip, in the file's own time.
        let from = CMTime(value: max(0, fromMs - part.startMs), timescale: 1000)
        let to = CMTimeMinimum(duration, CMTime(value: toMs - part.startMs, timescale: 1000))
        if to <= from { continue }
        let range = CMTimeRange(start: from, end: to)
        try videoTrack.insertTimeRange(range, of: sourceVideo, at: cursor)
        if !oriented {
          // Upright like the first file (the phone rarely turns mid-clip).
          videoTrack.preferredTransform = sourceVideo.preferredTransform
          oriented = true
        }
        if let sourceAudio = asset.tracks(withMediaType: .audio).first {
          if audioTrack == nil {
            audioTrack = composition.addMutableTrack(
              withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
          }
          try? audioTrack?.insertTimeRange(range, of: sourceAudio, at: cursor)
        }
        cursor = cursor + range.duration
      }
      if cursor == .zero { throw RecorderError("This clip's video is no longer available.") }

      guard
        let session = AVAssetExportSession(
          asset: composition, presetName: AVAssetExportPresetPassthrough)
      else { throw RecorderError("Could not export the video.") }
      let out = FileManager.default.temporaryDirectory
        .appendingPathComponent("Dashcam Replay \(Int(Date().timeIntervalSince1970)).mp4")
      try? FileManager.default.removeItem(at: out)
      session.outputURL = out
      session.outputFileType = .mp4
      session.exportAsynchronously {
        guard session.status == .completed else {
          completion(.failure(session.error ?? RecorderError("Export failed.")))
          return
        }
        saveToPhotos(out, completion: completion)
      }
    } catch {
      completion(.failure(error))
    }
  }

  private static func saveToPhotos(
    _ file: URL, completion: @escaping (Result<String, Error>) -> Void
  ) {
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        try? FileManager.default.removeItem(at: file)
        completion(.failure(RecorderError("Permission to add to Photos was refused.")))
        return
      }
      PHPhotoLibrary.shared().performChanges({
        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
      }) { ok, error in
        try? FileManager.default.removeItem(at: file)
        if ok {
          completion(.success("Photos"))
        } else {
          completion(.failure(error ?? RecorderError("Could not save to Photos.")))
        }
      }
    }
  }
}

extension RecorderError: LocalizedError {
  var errorDescription: String? { message }
}
