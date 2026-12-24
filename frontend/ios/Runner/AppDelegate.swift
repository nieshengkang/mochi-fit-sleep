import AuthenticationServices
import AVFoundation
import CryptoKit
import Flutter
import MediaPlayer
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let sleepAudioEngine = MochiSleepAudioEngine()
  private let secureStoreBridge = MochiKeychainStoreBridge()
  private let appleAuthBridge = MochiAppleSignInBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      MochiAuthLinkBridge.shared.handleIncoming(url: url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if MochiAuthLinkBridge.shared.handleIncoming(url: url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    sleepAudioEngine.attach(binaryMessenger: messenger)
    secureStoreBridge.attach(binaryMessenger: messenger)
    MochiAuthLinkBridge.shared.attach(binaryMessenger: messenger)
    appleAuthBridge.attach(binaryMessenger: messenger)
  }
}

private final class MochiSleepStreamHandler: NSObject, FlutterStreamHandler {
  var sink: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

/// Native iOS sleep-audio engine built on AVFoundation + MediaPlayer (zero pods).
/// Synthesizes a compact deterministic loop strictly as non-commercial technical
/// test audio until licensed pre-mixed tracks are supplied (Q01).
private final class MochiSleepAudioEngine {
  private let methodChannelName = "com.mochi.fitsleep/sleep_audio"
  private let eventChannelName = "com.mochi.fitsleep/sleep_audio/events"
  private let sampleRate: Double = 22050.0
  private let loopSeconds: Double = 6.0

  private let streamHandler = MochiSleepStreamHandler()
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?

  private var engine = AVAudioEngine()
  private var playerNode = AVAudioPlayerNode()
  private var loopBuffer: AVAudioPCMBuffer?
  private var progressTimer: Timer?
  private var observerTokens: [NSObjectProtocol] = []

  private var activeGeneration: Int = 0
  private var isPlaying: Bool = false
  private var sessionTitle: String = "雨声与猫呼噜"
  private var basePlayedFrames: Int64 = 0
  private var lastKnownFrames: Int64 = 0
  private var targetFrames: Int64 = Int64(1800.0 * 22050.0)
  private var fadeOutFrames: Int64 = Int64(15.0 * 22050.0)
  private var remoteCommandsConfigured: Bool = false

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let mc = FlutterMethodChannel(name: methodChannelName, binaryMessenger: binaryMessenger)
    let ec = FlutterEventChannel(name: eventChannelName, binaryMessenger: binaryMessenger)
    ec.setStreamHandler(streamHandler)
    mc.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    methodChannel = mc
    eventChannel = ec
    registerObserversIfNeeded()
    configureRemoteCommandsIfNeeded()
  }

  deinit {
    progressTimer?.invalidate()
    let nc = NotificationCenter.default
    for token in observerTokens {
      nc.removeObserver(token)
    }
    observerTokens.removeAll()
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "queryCapabilities":
      result([
        "supported": true,
        "supportsBackgroundAttempt": true,
        "notificationsDenied": false,
        "platform": "ios",
      ])
    case "startOrResume":
      let args = call.arguments as? [String: Any] ?? [:]
      let generation = (args["generation"] as? NSNumber)?.intValue ?? 0
      let title = (args["title"] as? String) ?? "雨声与猫呼噜"
      let offsetMs = (args["offsetMs"] as? NSNumber)?.int64Value ?? 0
      let totalMs = (args["totalMs"] as? NSNumber)?.int64Value ?? Int64(1800 * 1000)
      let fadeOutMs = (args["fadeOutMs"] as? NSNumber)?.int64Value ?? Int64(15 * 1000)
      result(startOrResume(generation: generation, title: title, offsetMs: offsetMs, totalMs: totalMs, fadeOutMs: fadeOutMs))
    case "pause":
      let args = call.arguments as? [String: Any] ?? [:]
      let generation = (args["generation"] as? NSNumber)?.intValue ?? 0
      pause(generation: generation)
      result(nil)
    case "stop":
      let args = call.arguments as? [String: Any] ?? [:]
      let generation = (args["generation"] as? NSNumber)?.intValue ?? 0
      stop(generation: generation)
      result(nil)
    case "currentPlayedMs":
      result(Int(framesToMs(currentPlayedFrames())))
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startOrResume(
    generation: Int,
    title: String,
    offsetMs: Int64,
    totalMs: Int64,
    fadeOutMs: Int64
  ) -> [String: Any] {
    teardownEngineOnly()

    let safeTotalMs = max(1000, totalMs)
    let safeOffsetMs = min(max(0, offsetMs), safeTotalMs)
    let safeFadeMs = min(max(0, fadeOutMs), safeTotalMs)

    activeGeneration = generation
    sessionTitle = title
    targetFrames = Int64((Double(safeTotalMs) * sampleRate) / 1000.0)
    fadeOutFrames = Int64((Double(safeFadeMs) * sampleRate) / 1000.0)
    basePlayedFrames = Int64((Double(safeOffsetMs) * sampleRate) / 1000.0)
    lastKnownFrames = basePlayedFrames

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [])
      try session.setActive(true)
    } catch {
      return [
        "accepted": false,
        "playedMs": Int(safeOffsetMs),
        "kind": "device",
        "message": "音频会话初始化失败，点播放重试",
      ]
    }

    guard let buffer = ensureLoopBuffer(),
          let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
      return [
        "accepted": false,
        "playedMs": Int(safeOffsetMs),
        "kind": "asset",
        "message": "测试音轨初始化失败，点播放重试",
      ]
    }

    engine = AVAudioEngine()
    playerNode = AVAudioPlayerNode()
    engine.attach(playerNode)
    engine.connect(playerNode, to: engine.mainMixerNode, format: format)
    engine.mainMixerNode.outputVolume = Float(fadeGain(for: basePlayedFrames))

    do {
      engine.prepare()
      try engine.start()
    } catch {
      teardownEngineOnly()
      return [
        "accepted": false,
        "playedMs": Int(safeOffsetMs),
        "kind": "device",
        "message": "音频引擎启动失败，点播放重试",
      ]
    }

    playerNode.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
    playerNode.play()
    isPlaying = true
    updateNowPlayingInfo(playing: true)
    startProgressTimer(generation: generation)

    emitEvent([
      "type": "started",
      "generation": generation,
      "playedMs": Int(safeOffsetMs),
    ])

    return [
      "accepted": true,
      "playedMs": Int(safeOffsetMs),
    ]
  }

  private func pause(generation: Int) {
    guard generation >= activeGeneration else { return }
    let playedFrames = currentPlayedFrames()
    lastKnownFrames = playedFrames
    teardownEngineOnly()
    updateNowPlayingInfo(playing: false)
    emitEvent([
      "type": "paused",
      "generation": activeGeneration,
      "playedMs": Int(framesToMs(playedFrames)),
      "reason": "user",
    ])
  }

  private func stop(generation: Int) {
    guard generation >= activeGeneration else { return }
    activeGeneration = generation
    teardownEngineOnly()
    deactivateAudioSession()
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }

  private func handleInterruption(reason: String, message: String) {
    guard isPlaying else { return }
    let gen = activeGeneration
    let playedFrames = currentPlayedFrames()
    lastKnownFrames = playedFrames
    teardownEngineOnly()
    updateNowPlayingInfo(playing: false)
    emitEvent([
      "type": "interrupted",
      "generation": gen,
      "playedMs": Int(framesToMs(playedFrames)),
      "reason": reason,
      "message": message,
    ])
  }

  private func startProgressTimer(generation: Int) {
    progressTimer?.invalidate()
    progressTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
      guard let self = self, self.isPlaying, generation == self.activeGeneration else {
        return
      }
      let frames = self.currentPlayedFrames()
      self.lastKnownFrames = frames
      self.engine.mainMixerNode.outputVolume = Float(self.fadeGain(for: frames))
      self.updateNowPlayingInfo(playing: true)

      let playedMs = Int(self.framesToMs(frames))
      if frames >= self.targetFrames {
        self.engine.mainMixerNode.outputVolume = 0.0
        self.teardownEngineOnly()
        self.deactivateAudioSession()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        self.emitEvent([
          "type": "completed",
          "generation": generation,
          "playedMs": Int(self.framesToMs(self.targetFrames)),
        ])
      } else {
        self.emitEvent([
          "type": "progress",
          "generation": generation,
          "playedMs": playedMs,
          "buffering": false,
        ])
      }
    }
  }

  private func currentPlayedFrames() -> Int64 {
    guard isPlaying,
          let lastRender = playerNode.lastRenderTime,
          let playerTime = playerNode.playerTime(forNodeTime: lastRender),
          playerTime.sampleTime >= 0 else {
      return min(max(0, lastKnownFrames), targetFrames)
    }
    let ratio = playerTime.sampleRate > 0 ? (sampleRate / playerTime.sampleRate) : 1.0
    let delta = Int64(Double(playerTime.sampleTime) * ratio)
    return min(max(lastKnownFrames, basePlayedFrames + delta), targetFrames)
  }

  private func fadeGain(for frames: Int64) -> Double {
    let remaining = targetFrames - frames
    if fadeOutFrames <= 0 || remaining >= fadeOutFrames {
      return 1.0
    }
    return min(max(0.0, Double(remaining) / Double(fadeOutFrames)), 1.0)
  }

  private func framesToMs(_ frames: Int64) -> Int64 {
    return Int64((Double(frames) * 1000.0) / sampleRate)
  }

  private func teardownEngineOnly() {
    progressTimer?.invalidate()
    progressTimer = nil
    isPlaying = false
    playerNode.stop()
    if engine.isRunning {
      engine.stop()
    }
    engine.reset()
  }

  private func deactivateAudioSession() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func registerObserversIfNeeded() {
    guard observerTokens.isEmpty else { return }
    let nc = NotificationCenter.default
    observerTokens.append(
      nc.addObserver(
        forName: AVAudioSession.interruptionNotification,
        object: nil,
        queue: .main
      ) { [weak self] notification in
        guard let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else {
          return
        }
        if type == .began {
          self?.handleInterruption(reason: "call", message: "播放已中断，点播放继续")
        }
        // On .ended we intentionally DO NOT auto-resume playback (C10).
      }
    )

    observerTokens.append(
      nc.addObserver(
        forName: AVAudioSession.routeChangeNotification,
        object: nil,
        queue: .main
      ) { [weak self] notification in
        guard let rawReason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else {
          return
        }
        if reason == .oldDeviceUnavailable {
          self?.handleInterruption(reason: "routeChanged", message: "耳机已断开，已暂停播放")
        }
      }
    )

    observerTokens.append(
      nc.addObserver(
        forName: .AVAudioEngineConfigurationChange,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        guard let self = self, self.isPlaying else { return }
        self.handleInterruption(reason: "routeChanged", message: "音频输出设备变化，已暂停播放")
      }
    )
  }

  private func configureRemoteCommandsIfNeeded() {
    guard !remoteCommandsConfigured else { return }
    remoteCommandsConfigured = true
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.isEnabled = true
    center.pauseCommand.isEnabled = true
    center.stopCommand.isEnabled = true
    // Intentionally disable scrubbing/seeking per PRD §07.
    center.changePlaybackPositionCommand.isEnabled = false
    center.seekForwardCommand.isEnabled = false
    center.seekBackwardCommand.isEnabled = false

    center.playCommand.addTarget { [weak self] _ in
      guard let self = self else { return .commandFailed }
      self.emitEvent(["type": "remoteCommand", "generation": self.activeGeneration, "command": "play"])
      return .success
    }
    center.pauseCommand.addTarget { [weak self] _ in
      guard let self = self else { return .commandFailed }
      self.emitEvent(["type": "remoteCommand", "generation": self.activeGeneration, "command": "pause"])
      return .success
    }
    center.stopCommand.addTarget { [weak self] _ in
      guard let self = self else { return .commandFailed }
      self.emitEvent(["type": "remoteCommand", "generation": self.activeGeneration, "command": "stop"])
      return .success
    }
  }

  private func updateNowPlayingInfo(playing: Bool) {
    let elapsedSec = Double(framesToMs(currentPlayedFrames())) / 1000.0
    let durationSec = Double(framesToMs(targetFrames)) / 1000.0
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: sessionTitle,
      MPMediaItemPropertyArtist: "煤球运动睡眠助手（测试音轨）",
      MPMediaItemPropertyPlaybackDuration: durationSec,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsedSec,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
  }

  /// Original deterministic 6-second mono loop synthesizing gentle rain noise
  /// and soft breath-modulated warmth (strictly non-commercial test audio).
  private func ensureLoopBuffer() -> AVAudioPCMBuffer? {
    if let existing = loopBuffer {
      return existing
    }
    let totalFrames = AVAudioFrameCount(sampleRate * loopSeconds)
    let crossfadeFrames = Int(sampleRate * 0.25)
    guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames),
          let channelData = buffer.floatChannelData?[0] else {
      return nil
    }
    buffer.frameLength = totalFrames

    var rng: UInt32 = 0x5A17C3E1
    var smooth1: Double = 0.0
    var smooth2: Double = 0.0
    let totalInt = Int(totalFrames)
    var raw = [Float](repeating: 0.0, count: totalInt + crossfadeFrames)
    let twoPi = 2.0 * Double.pi

    for i in 0..<(totalInt + crossfadeFrames) {
      rng = rng &* 1664525 &+ 1013904223
      let white = (Double(rng) / 2147483648.0) - 1.0
      smooth1 = 0.94 * smooth1 + 0.06 * white
      smooth2 = 0.85 * smooth2 + 0.15 * smooth1
      let t = Double(i) / sampleRate
      let breath = 0.55 + 0.45 * sin(twoPi * (1.0 / 3.0) * t)
      let rumble = 0.035 * breath * sin(twoPi * 36.0 * t)
      raw[i] = Float(0.28 * smooth2 + rumble)
    }

    for i in 0..<totalInt {
      var sample = raw[i]
      if i < crossfadeFrames {
        let blend = Float(i) / Float(crossfadeFrames)
        sample = raw[totalInt + i] * (1.0 - blend) + raw[i] * blend
      }
      channelData[i] = max(-0.85, min(0.85, sample * 0.45))
    }

    loopBuffer = buffer
    return buffer
  }

  private func emitEvent(_ payload: [String: Any]) {
    DispatchQueue.main.async { [weak self] in
      self?.streamHandler.sink?(payload)
    }
  }
}

/// Zero-dependency iOS Keychain bridge for auth tokens (strictly isolated from device theme).
private final class MochiKeychainStoreBridge {
  private let channelName = "com.mochi.fitsleep/secure_store"
  private let serviceName = "com.mochi.fitsleep.auth"
  private var channel: FlutterMethodChannel?

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let mc = FlutterMethodChannel(name: channelName, binaryMessenger: binaryMessenger)
    mc.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    channel = mc
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    guard let key = args["key"] as? String, !key.isEmpty else {
      result(FlutterError(code: "INVALID_KEY", message: "Secure store key must be non-empty", details: nil))
      return
    }
    switch call.method {
    case "read":
      result(read(key: key))
    case "write":
      guard let value = args["value"] as? String else {
        result(FlutterError(code: "INVALID_VALUE", message: "Secure store value must be non-null", details: nil))
        return
      }
      if write(key: key, value: value) {
        result(nil)
      } else {
        result(FlutterError(code: "SECURE_STORE_ERROR", message: "Keychain write failed", details: nil))
      }
    case "delete":
      delete(key: key)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func read(key: String) -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: serviceName,
      kSecAttrAccount as String: key,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else {
      return nil
    }
    return String(data: data, encoding: .utf8)
  }

  private func write(key: String, value: String) -> Bool {
    guard let data = value.data(using: .utf8) else { return false }
    let baseQuery: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: serviceName,
      kSecAttrAccount as String: key,
    ]
    let updateAttributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttributes as CFDictionary)
    if updateStatus == errSecSuccess {
      return true
    }
    if updateStatus != errSecItemNotFound {
      return false
    }
    var addQuery = baseQuery
    addQuery[kSecValueData as String] = data
    addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
  }

  private func delete(key: String) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: serviceName,
      kSecAttrAccount as String: key,
    ]
    SecItemDelete(query as CFDictionary)
  }
}

/// Shared deep-link callback router for `mochifitsleep://auth/wechat-callback`.
final class MochiAuthLinkBridge: NSObject, FlutterStreamHandler {
  static let shared = MochiAuthLinkBridge()

  private let methodChannelName = "com.mochi.fitsleep/auth_links"
  private let eventChannelName = "com.mochi.fitsleep/auth_links/events"
  private let allowedScheme = "mochifitsleep"

  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var pendingInitialLink: String?

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let mc = FlutterMethodChannel(name: methodChannelName, binaryMessenger: binaryMessenger)
    let ec = FlutterEventChannel(name: eventChannelName, binaryMessenger: binaryMessenger)
    ec.setStreamHandler(self)
    mc.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "getInitialLink" {
        let link = self.pendingInitialLink
        self.pendingInitialLink = nil
        result(link)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    methodChannel = mc
    eventChannel = ec
  }

  @discardableResult
  func handleIncoming(url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(), scheme == allowedScheme else {
      return false
    }
    let raw = url.absoluteString
    if let sink = eventSink {
      DispatchQueue.main.async {
        sink(raw)
      }
    } else {
      pendingInitialLink = raw
    }
    return true
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }
}

/// Native Sign in with Apple bridge (AuthenticationServices, zero third-party pods).
private final class MochiAppleSignInBridge: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
  private let channelName = "com.mochi.fitsleep/apple_auth"
  private var channel: FlutterMethodChannel?
  private var pendingResult: FlutterResult?
  private var activeController: ASAuthorizationController?

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let mc = FlutterMethodChannel(name: channelName, binaryMessenger: binaryMessenger)
    mc.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    channel = mc
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "signIn" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard pendingResult == nil else {
      result([
        "status": "failed",
        "message": "已有进行中的 Apple 登录请求，请稍候。",
      ])
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    guard let rawNonce = args["nonce"] as? String, rawNonce.count >= 16 else {
      result([
        "status": "failed",
        "message": "Apple 登录参数不完整，请重试。",
      ])
      return
    }

    pendingResult = result
    let provider = ASAuthorizationAppleIDProvider()
    let request = provider.createRequest()
    request.requestedScopes = []
    request.nonce = sha256Hex(rawNonce)

    let controller = ASAuthorizationController(authorizationRequests: [request])
    controller.delegate = self
    controller.presentationContextProvider = self
    activeController = controller
    controller.performRequests()
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    for scene in UIApplication.shared.connectedScenes {
      if let windowScene = scene as? UIWindowScene {
        if let keyWindow = windowScene.windows.first(where: { $0.isKeyWindow }) {
          return keyWindow
        }
        if let first = windowScene.windows.first {
          return first
        }
      }
    }
    return UIWindow()
  }

  func authorizationController(
    controller: ASAuthorizationController,
    didCompleteWithAuthorization authorization: ASAuthorization
  ) {
    guard let reply = pendingResult else { return }
    pendingResult = nil
    activeController = nil
    guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
          let tokenData = credential.identityToken,
          let tokenString = String(data: tokenData, encoding: .utf8),
          tokenString.count >= 16 else {
      reply([
        "status": "failed",
        "message": "未能获取有效的 Apple 身份令牌，请稍后重试。",
      ])
      return
    }
    reply([
      "status": "authorized",
      "identityToken": tokenString,
    ])
  }

  func authorizationController(
    controller: ASAuthorizationController,
    didCompleteWithError error: Error
  ) {
    guard let reply = pendingResult else { return }
    pendingResult = nil
    activeController = nil
    let nsError = error as NSError
    if nsError.domain == ASAuthorizationError.errorDomain,
       let code = ASAuthorizationError.Code(rawValue: nsError.code) {
      switch code {
      case .canceled:
        reply([
          "status": "cancelled",
          "message": "已取消 Apple 登录。",
        ])
        return
      case .notHandled, .unknown:
        reply([
          "status": "unavailable",
          "message": "当前测试包尚未配置 Apple 登录资质，请继续游客体验或使用其他方式。",
        ])
        return
      default:
        break
      }
    }
    reply([
      "status": "failed",
      "message": "Apple 登录未能完成，请稍后重试。",
    ])
  }

  private func sha256Hex(_ input: String) -> String {
    let digest = SHA256.hash(data: Data(input.utf8))
    return digest.map { String(format: "%02x", $0) }.joined()
  }
}
