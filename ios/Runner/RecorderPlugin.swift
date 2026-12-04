import AVFoundation
import Flutter
import UIKit

/// The bridge between Dart and the iPhone recorder: the same channels, the
/// same calls and the same events as Android's `MainActivity.kt`, so
/// lib/recording/native_capture.dart works unchanged on both phones.
///  - MethodChannel "dashcam/recorder": start, motionConfig, zoom, stop,
///    freeSpace, exportClip, notificationStatus (nothing to do on iPhone);
///  - EventChannel "dashcam/recorder/events": segment, rotation, motion,
///    error.
final class RecorderPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let textures: FlutterTextureRegistry
  private var events: FlutterEventSink?
  private var recorder: GaplessRecorder?

  init(textures: FlutterTextureRegistry) {
    self.textures = textures
    super.init()
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = RecorderPlugin(textures: registrar.textures())
    let methods = FlutterMethodChannel(
      name: "dashcam/recorder", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(plugin, channel: methods)
    let events = FlutterEventChannel(
      name: "dashcam/recorder/events", binaryMessenger: registrar.messenger())
    events.setStreamHandler(plugin)
  }

  func onListen(withArguments arguments: Any?, eventSink sink: @escaping FlutterEventSink)
    -> FlutterError?
  {
    events = sink
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    events = nil
    return nil
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "start":
      start(args, result: result)

    case "motionConfig":
      recorder?.setMotionConfig(
        sensitivity: (args["sensitivity"] as? NSNumber)?.intValue ?? 1,
        zone: RecorderPlugin.zone(args["zone"]),
        ignoreWind: args["ignoreWind"] as? Bool ?? true)
      result(nil)

    case "notificationStatus":
      // Android shows it in the recording notification; iPhone has none.
      result(nil)

    case "freeSpace":
      let home = URL(fileURLWithPath: NSHomeDirectory())
      let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      if let free = values?.volumeAvailableCapacityForImportantUsage {
        result(NSNumber(value: free))
      } else {
        result(nil)
      }

    case "zoom":
      recorder?.setZoom((args["value"] as? NSNumber)?.doubleValue ?? 1)
      result(nil)

    case "exportClip":
      let parts = (args["parts"] as? [[String: Any]] ?? []).compactMap { p -> ClipExporter.Part? in
        guard let path = p["path"] as? String, let start = p["startMs"] as? NSNumber else {
          return nil
        }
        return ClipExporter.Part(path: path, startMs: start.int64Value)
      }
      let fromMs = (args["fromMs"] as? NSNumber)?.int64Value ?? 0
      let toMs = (args["toMs"] as? NSNumber)?.int64Value ?? 0
      ClipExporter.export(parts: parts, fromMs: fromMs, toMs: toMs) { outcome in
        DispatchQueue.main.async {
          switch outcome {
          case .success(let where_): result(where_)
          case .failure(let error):
            result(FlutterError(code: "export", message: error.localizedDescription, details: nil))
          }
        }
      }

    case "stop":
      let r = recorder
      recorder = nil
      if let r = r {
        r.stop { result(nil) }
      } else {
        result(nil)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func start(_ args: [String: Any], result: @escaping FlutterResult) {
    let segmentMs = (args["segmentMs"] as? NSNumber)?.intValue ?? 5000
    let facing = args["facing"] as? String ?? "back"
    let audio = args["audio"] as? Bool ?? false
    let lines = (args["lines"] as? NSNumber)?.intValue ?? 720
    let motion = args["motion"] as? Bool ?? false
    let sensitivity = (args["sensitivity"] as? NSNumber)?.intValue ?? 1
    let zone = RecorderPlugin.zone(args["zone"])
    let ignoreWind = args["ignoreWind"] as? Bool ?? true

    RecorderPlugin.access(.video) { cameraOk in
      guard cameraOk else {
        result(FlutterError(code: "permission", message: "Camera permission was refused.", details: nil))
        return
      }
      // No microphone permission: record without sound.
      let afterMic: (Bool) -> Void = { micOk in
        let begin = {
          let r = GaplessRecorder(textures: self.textures) { [weak self] event in
            self?.events?(event)
          }
          self.recorder = r
          r.start(
            segmentLengthMs: segmentMs, facing: facing, withAudio: audio && micOk,
            lines: lines, motion: motion, sensitivity: sensitivity, zone: zone,
            ignoreWind: ignoreWind,
            onReady: { info in result(info) },
            onError: { message in
              result(FlutterError(code: "camera", message: message, details: nil))
            })
        }
        // A previous recording still running (camera switched…): stop it first.
        if let old = self.recorder {
          self.recorder = nil
          old.stop(done: begin)
        } else {
          begin()
        }
      }
      if audio {
        RecorderPlugin.access(.audio, then: afterMic)
      } else {
        afterMic(false)
      }
    }
  }

  /// Asks for the camera or microphone permission if needed; [then] runs
  /// on the main thread.
  private static func access(_ type: AVMediaType, then: @escaping (Bool) -> Void) {
    switch AVCaptureDevice.authorizationStatus(for: type) {
    case .authorized:
      then(true)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: type) { ok in
        DispatchQueue.main.async { then(ok) }
      }
    default:
      then(false)
    }
  }

  /// [left, top, right, bottom] from Dart, or nil for the whole image.
  private static func zone(_ value: Any?) -> [Float]? {
    guard let list = value as? [NSNumber], list.count == 4 else { return nil }
    return list.map { $0.floatValue }
  }
}
