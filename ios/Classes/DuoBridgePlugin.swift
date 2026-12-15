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
  // Stops retries left over from an earlier listen.
  private var listenGeneration = 0
  // Each engine registers its own instance; this ties it to that engine's view.
  // Strong is safe: the registrar holds its engine weakly.
  private var registrar: FlutterPluginRegistrar?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DuoBridgePlugin()
    instance.registrar = registrar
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
    listenGeneration += 1
    let generation = listenGeneration
    MainActor.assumeIsolated { self.attachProbe(attempt: 0, generation: generation) }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    lastPayload = nil
    listenGeneration += 1
    MainActor.assumeIsolated {
      self.probe?.removeFromSuperview()
      self.probe = nil
    }
    return nil
  }

  // MARK: Probe lifecycle

  @MainActor
  private func attachProbe(attempt: Int, generation: Int) {
    guard sink != nil, probe == nil, generation == listenGeneration else { return }

    guard #available(iOS 27.1, *) else {
      send(["supported": false])
      return
    }

    // The view may not be in a window yet: on a cold start, or for an add-to-app
    // engine started before its view controller. Retry fast for 3 s, then
    // report no fold and keep checking once a second until the view shows up.
    guard let host = hostView() else {
      if attempt == 30 { send(["supported": false]) }
      let delay: TimeInterval = attempt < 30 ? 0.1 : 1
      DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
        self?.attachProbe(attempt: attempt + 1, generation: generation)
      }
      return
    }

    let probe = DuoProbeView(
      frame: host.bounds,
      onChange: { [weak self] payload in self?.send(payload) },
      onLeftWindow: { [weak self] in
        guard let self else { return }
        self.followEngine(attempt: 0, generation: self.listenGeneration)
      }
    )
    probe.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    probe.isUserInteractionEnabled = false
    probe.backgroundColor = .clear
    probe.isAccessibilityElement = false
    probe.accessibilityElementsHidden = true
    host.insertSubview(probe, at: 0)
    self.probe = probe
  }

  /// A cached add-to-app engine can move to a new view controller. When the
  /// probe's view leaves the screen, move the probe to the engine's current
  /// view once it shows; if the same view comes back, nothing to do.
  @MainActor
  private func followEngine(attempt: Int, generation: Int) {
    guard sink != nil, generation == listenGeneration, let probe,
          probe.window == nil else { return }
    if let host = hostView(), host !== probe.superview {
      probe.frame = host.bounds
      host.insertSubview(probe, at: 0)
      return
    }
    let delay: TimeInterval = attempt < 30 ? 0.1 : 1
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      self?.followEngine(attempt: attempt + 1, generation: generation)
    }
  }

  private func send(_ payload: [String: Any]) {
    let dict = NSDictionary(dictionary: payload)
    if let last = lastPayload, last.isEqual(dict) { return }
    lastPayload = dict
    sink?(payload)
  }

  // MARK: Finding the Flutter view

  /// The view this plugin's engine draws into, once it is in a window. With
  /// several Flutter views (add-to-app), each engine tracks only its own.
  /// Falls back to a window search only if the registrar is gone.
  @MainActor
  private func hostView() -> UIView? {
    guard let registrar else { return Self.findFlutterView() }
    guard let vc = registrar.viewController else { return nil }
    guard vc.isViewLoaded, vc.view.window != nil else { return nil }
    return vc.view
  }

  /// Fallback: the first Flutter view in any window scene.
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
  private let onLeftWindow: @MainActor () -> Void
  private var hinge: [String: Any]?
  private var divisions: [[String: Any]] = []
  private var occlusions: [[String: Any]] = []

  override class var requiresConstraintBasedLayout: Bool { true }

  init(
    frame: CGRect,
    onChange: @escaping ([String: Any]) -> Void,
    onLeftWindow: @escaping @MainActor () -> Void
  ) {
    self.onChange = onChange
    self.onLeftWindow = onLeftWindow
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
    if window == nil {
      // Let UIKit finish the move before the plugin acts on it.
      DispatchQueue.main.async { [weak self] in self?.onLeftWindow() }
    } else {
      setNeedsUpdateConstraints()
    }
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
