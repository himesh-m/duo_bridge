import Flutter
import UIKit

/// Streams iPhone Duo fold regions and hinge state to Dart over
/// the `duo_bridge/state` event channel.
///
/// How it works: a transparent, non-interactive probe view is added to the
/// FlutterViewController's view. It reads `reservedRegions(kind:options:)`
/// inside `updateConstraints()` — UIKit tracks regions read there and calls
/// `updateConstraints()` again whenever they change — and hosts a
/// `UIHingeInteraction` for the hinge angle and status.
///
/// Requires building with Xcode 27.1+ (iOS 27.1 SDK). On older iOS versions
/// the plugin reports `supported: false`.
public final class DuoBridgePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var probe: UIView?
  private var lastPayload: NSDictionary?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DuoBridgePlugin()
    let channel = FlutterEventChannel(
      name: "duo_bridge/state",
      binaryMessenger: registrar.messenger()
    )
    channel.setStreamHandler(instance)
  }

  // MARK: FlutterStreamHandler

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    MainActor.assumeIsolated { self.attachProbe(attempt: 0) }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    lastPayload = nil
    MainActor.assumeIsolated {
      self.probe?.removeFromSuperview()
      self.probe = nil
    }
    return nil
  }

  // MARK: Probe lifecycle

  @MainActor
  private func attachProbe(attempt: Int) {
    guard sink != nil, probe == nil else { return }

    guard #available(iOS 27.1, *) else {
      send(["supported": false])
      return
    }

    // The Flutter view may not be in a window yet on a cold start; retry briefly.
    guard let host = Self.findFlutterView() else {
      if attempt < 30 {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
          self?.attachProbe(attempt: attempt + 1)
        }
      } else {
        send(["supported": false])
      }
      return
    }

    let probe = DuoProbeView(frame: host.bounds) { [weak self] payload in
      self?.send(payload)
    }
    probe.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    probe.isUserInteractionEnabled = false
    probe.backgroundColor = .clear
    probe.isAccessibilityElement = false
    probe.accessibilityElementsHidden = true
    host.insertSubview(probe, at: 0)
    self.probe = probe
  }

  private func send(_ payload: [String: Any]) {
    let dict = NSDictionary(dictionary: payload)
    if let last = lastPayload, last.isEqual(dict) { return }
    lastPayload = dict
    sink?(payload)
  }

  // MARK: Finding the Flutter view

  @MainActor
  private static func findFlutterView() -> UIView? {
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      for window in windowScene.windows {
        if let vc = findFlutterViewController(in: window.rootViewController) {
          return vc.view
        }
      }
    }
    return nil
  }

  @MainActor
  private static func findFlutterViewController(
    in vc: UIViewController?
  ) -> FlutterViewController? {
    guard let vc else { return nil }
    if let flutterVC = vc as? FlutterViewController { return flutterVC }
    for child in vc.children {
      if let found = findFlutterViewController(in: child) { return found }
    }
    return nil
  }
}

// MARK: - Probe view

@available(iOS 27.1, *)
final class DuoProbeView: UIView {
  private let onChange: ([String: Any]) -> Void
  private var hinge: [String: Any]?
  private var divisions: [[String: Any]] = []
  private var occlusions: [[String: Any]] = []

  override class var requiresConstraintBasedLayout: Bool { true }

  init(frame: CGRect, onChange: @escaping ([String: Any]) -> Void) {
    self.onChange = onChange
    super.init(frame: frame)

    // Hinge = input signal (angle, status). Apple: don't use it for layout.
    let interaction = UIHingeInteraction { [weak self] _, update in
      guard let self else { return }
      if let h = update.hinge {
        self.hinge = [
          "angle": Double(h.angle),          // radians, 0 = shut, π = flat
          "status": Self.statusName(h.status),
        ]
      } else {
        self.hinge = nil
      }
      self.publish()
    }
    addInteraction(interaction)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var bounds: CGRect {
    didSet {
      if oldValue.size != bounds.size { setNeedsUpdateConstraints() }
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    setNeedsUpdateConstraints()
  }

  // Regions = layout signal. UIKit re-runs this when regions change.
  override func updateConstraints() {
    divisions = reservedRegions(kind: .division, options: .includeInactive)
      .map(Self.encode)
    occlusions = reservedRegions(kind: .occlusion, options: .includeInactive)
      .map(Self.encode)
    publish()
    super.updateConstraints()
  }

  private func publish() {
    var payload: [String: Any] = [
      "supported": true,
      "divisions": divisions,
      "occlusions": occlusions,
    ]
    if let hinge { payload["hinge"] = hinge }
    onChange(payload)
  }

  /// Frames are in the probe's coordinates, which match the Flutter view.
  /// iOS points == Flutter logical pixels. Frames already include margins.
  private static func encode(_ region: UIView.ReservedRegion) -> [String: Any] {
    [
      "x": Double(region.frame.origin.x),
      "y": Double(region.frame.origin.y),
      "width": Double(region.frame.size.width),
      "height": Double(region.frame.size.height),
      "active": region.isActive,
    ]
  }

  private static func statusName(_ status: UIHinge.Status) -> String {
    switch status {
    case .closed: return "closed"
    case .partiallyOpen: return "partiallyOpen"
    case .fullyOpen: return "fullyOpen"
    case .unknown: return "unknown"
    @unknown default: return "unknown"
    }
  }
}
