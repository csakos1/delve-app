import CoreHaptics
import Flutter
import UIKit

/// The haptics channel on the iPhone (I2) – the iOS twin of `Haptics.kt`.
/// Dart sends a recipe as Android composition steps (a primitive, its
/// strength 0–1 and the pause after the step before it); this draws each
/// primitive with Core Haptics – a tap (transient) or a short buzz
/// (continuous) shaped by an intensity curve – and starts a step when the
/// one before it has ended, by the Pixel's lengths, so a recipe keeps the
/// rhythm it was tuned with. A new recipe cuts the one still playing (as
/// Android's vibrator does); `cancel` stops it. The iPad has no Taptic
/// Engine: `supportsHaptics` is false and nothing plays (Dart does not ask:
/// `PlatformCaps.haptics`).
///
/// The engine runs while the app is in front – started at launch and again
/// whenever a scene becomes active (the system stops it in the background)
/// – so the first tap does not wait for a start.
final class DelveHaptics: NSObject {
  static let channelName = "hu.csakos.delve/haptics"

  private let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
  private var engine: CHHapticEngine?
  private var running = false
  private var starting = false
  private var player: CHHapticPatternPlayer?
  private var channel: FlutterMethodChannel?

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result)
    }
    self.channel = channel
    NotificationCenter.default.addObserver(
      self, selector: #selector(warmUp), name: UIScene.didActivateNotification, object: nil)
    warmUp()
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      guard let args = call.arguments as? [String: Any],
        let raw = args["steps"] as? [[String: Any]]
      else {
        result(FlutterError(code: "args", message: "steps", details: nil))
        return
      }
      let start = DispatchTime.now().uptimeNanoseconds
      let played = play(raw.compactMap(Step.init))
      // how long this side took, for the lab's latency test
      let micros = (DispatchTime.now().uptimeNanoseconds - start) / 1000
      result(["played": played, "micros": Int(micros)])
    case "cancel":
      result(cancel())
    case "capabilities":
      result(capabilities())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - the engine

  private func makeEngine() -> CHHapticEngine? {
    if let engine { return engine }
    guard supported, let made = try? CHHapticEngine() else { return nil }
    made.playsHapticsOnly = true
    made.isAutoShutdownEnabled = false
    // the background, an interruption: started again on the next activation
    // or the next haptic
    made.stoppedHandler = { [weak self] _ in
      DispatchQueue.main.async {
        self?.running = false
        self?.player = nil
      }
    }
    // the haptic server restarted: the players are gone
    made.resetHandler = { [weak self] in
      DispatchQueue.main.async {
        self?.running = false
        self?.player = nil
        self?.warmUp()
      }
    }
    engine = made
    return made
  }

  /// Starts the engine ahead of the first haptic (a start takes tens of ms).
  @objc private func warmUp() {
    guard !running, !starting, let engine = makeEngine() else { return }
    starting = true
    engine.start { [weak self] error in
      DispatchQueue.main.async {
        self?.starting = false
        if error == nil { self?.running = true }
      }
    }
  }

  // MARK: - recipes

  /// One step of a recipe, as Dart sends it (`HapticStep.wire`).
  private struct Step {
    let primitive: String
    let scale: Float
    let delay: TimeInterval

    init?(_ map: [String: Any]) {
      guard let p = map["p"] as? String else { return nil }
      primitive = p
      scale = min(max((map["s"] as? NSNumber)?.floatValue ?? 0, 0), 1)
      delay = TimeInterval(min(max((map["d"] as? NSNumber)?.intValue ?? 0, 0), 1000)) / 1000
    }
  }

  /// What a primitive is made of on the Taptic Engine.
  private enum Part {
    /// A tap: its intensity at strength 1, its sharpness (0 dull – 1 crisp).
    case tap(Float, Float)

    /// A buzz [duration] long; its intensity over the buzz is [shape]
    /// (points at 0–1 of the duration, multiplying the intensity).
    case buzz(Float, Float, duration: TimeInterval, shape: [(TimeInterval, Float)])
  }

  /// The primitives by the names Dart uses; the length is the Pixel's
  /// (`getPrimitiveDurations`, H0) – where the next step starts.
  private static let feels: [String: (parts: [Part], length: TimeInterval)] = [
    "click": ([.tap(1.0, 0.7)], 0.029),
    "tick": ([.tap(0.6, 0.95)], 0.005),
    "lowTick": ([.tap(0.8, 0.25)], 0.012),
    "quickRise": ([.buzz(1.0, 0.5, duration: 0.15, shape: [(0, 0.1), (1, 1)])], 0.15),
    "slowRise": (
      [.buzz(1.0, 0.35, duration: 0.5, shape: [(0, 0.05), (0.6, 0.4), (1, 1)])], 0.5
    ),
    "quickFall": ([.buzz(1.0, 0.5, duration: 0.1, shape: [(0, 1), (1, 0.1)])], 0.1),
    // a dull knock, then its rumble dying away
    "thud": ([.tap(1.0, 0.1), .buzz(0.6, 0.1, duration: 0.25, shape: [(0, 1), (1, 0)])], 0.3),
    "spin": ([.buzz(0.7, 0.5, duration: 0.133, shape: [(0, 0.3), (0.5, 1), (1, 0.3)])], 0.133),
  ]

  private static let names = [
    "click", "tick", "lowTick", "quickRise", "slowRise", "quickFall", "thud", "spin",
  ]

  /// Plays [steps]; false when nothing could be played.
  private func play(_ steps: [Step]) -> Bool {
    let audible = steps.filter { $0.scale > 0 }
    guard !audible.isEmpty, let engine = makeEngine() else { return false }
    do {
      if !running {
        // not warmed up (yet): the first haptic waits for the start
        try engine.start()
        running = true
      }
      let next = try engine.makePlayer(with: Self.pattern(audible))
      try? player?.stop(atTime: CHHapticTimeImmediate)
      try next.start(atTime: CHHapticTimeImmediate)
      player = next
      return true
    } catch {
      running = false
      player = nil
      return false
    }
  }

  private static func pattern(_ steps: [Step]) throws -> CHHapticPattern {
    var events: [CHHapticEvent] = []
    var curves: [CHHapticParameterCurve] = []
    var at: TimeInterval = 0
    for step in steps {
      at += step.delay
      let feel = feels[step.primitive] ?? feels["tick"]!
      for part in feel.parts {
        switch part {
        case let .tap(intensity, sharpness):
          events.append(
            CHHapticEvent(
              eventType: .hapticTransient,
              parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity * step.scale),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
              ],
              relativeTime: at))
        case let .buzz(intensity, sharpness, duration, shape):
          events.append(
            CHHapticEvent(
              eventType: .hapticContinuous,
              parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity * step.scale),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
              ],
              relativeTime: at,
              duration: duration))
          var points = shape.map {
            CHHapticParameterCurve.ControlPoint(relativeTime: $0.0 * duration, value: $0.1)
          }
          // a curve holds its last value: back to 1 for the steps after it
          points.append(CHHapticParameterCurve.ControlPoint(relativeTime: duration + 0.001, value: 1))
          curves.append(
            CHHapticParameterCurve(
              parameterID: .hapticIntensityControl, controlPoints: points, relativeTime: at))
        }
      }
      at += feel.length
    }
    return try CHHapticPattern(events: events, parameterCurves: curves)
  }

  /// Stops what is playing; false without a Taptic Engine.
  private func cancel() -> Bool {
    guard supported else { return false }
    try? player?.stop(atTime: CHHapticTimeImmediate)
    player = nil
    return true
  }

  /// What this iPhone can do (the lab's Device section).
  private func capabilities() -> [String: Any] {
    let hardware = CHHapticEngine.capabilitiesForHardware()
    var primitives: [String: Bool] = [:]
    var durations: [String: Int] = [:]
    for name in Self.names {
      primitives[name] = hardware.supportsHaptics
      if let feel = Self.feels[name] {
        durations[name] = Int((feel.length * 1000).rounded())
      }
    }
    return [
      "os": "iOS",
      "version": UIDevice.current.systemVersion,
      "model": Self.machine(),
      "hasVibrator": hardware.supportsHaptics,
      "audio": hardware.supportsAudio,
      "running": running,
      "primitives": primitives,
      "durations": durations,
    ]
  }

  /// `iPhone18,2`: the model's identifier.
  private static func machine() -> String {
    var info = utsname()
    uname(&info)
    return withUnsafeBytes(of: &info.machine) { raw in
      String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
    }
  }
}
