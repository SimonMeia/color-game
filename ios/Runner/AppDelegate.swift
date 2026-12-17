import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let answerHaptics = FlutterMethodChannel(
      name: "dev.meia.color_game/haptics",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let feedback = UINotificationFeedbackGenerator()
    answerHaptics.setMethodCallHandler { call, result in
      guard call.method == "answer" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let correct = call.arguments as? Bool else {
        result(FlutterError(code: "invalid_answer", message: "Expected a Boolean answer.", details: nil))
        return
      }
      feedback.notificationOccurred(correct ? .success : .error)
      result(nil)
    }
  }
}
