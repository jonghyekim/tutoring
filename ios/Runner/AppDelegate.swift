import Flutter
import UIKit

// iOS 27부터는 UIScene 생명주기를 쓰지 않는 앱이 실행 즉시 종료된다.
// Flutter 3.29는 SceneDelegate를 기본 제공하지 않으므로, 엔진을 앱 델리게이트에서
// 먼저 만들어 플러그인을 등록하고, SceneDelegate가 그 엔진으로 화면을 띄운다.
@main
@objc class AppDelegate: FlutterAppDelegate {
  lazy var flutterEngine = FlutterEngine(name: "tugether")

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()
    GeneratedPluginRegistrant.register(with: flutterEngine)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(
      name: "Default Configuration",
      sessionRole: connectingSceneSession.role
    )
    configuration.delegateClass = SceneDelegate.self
    return configuration
  }
}

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate
    else { return }

    let controller = FlutterViewController(
      engine: appDelegate.flutterEngine,
      nibName: nil,
      bundle: nil
    )
    let window = UIWindow(windowScene: windowScene)
    window.rootViewController = controller
    appDelegate.window = window
    self.window = window
    window.makeKeyAndVisible()

    if let context = connectionOptions.urlContexts.first {
      forward(url: context.url)
    }
  }

  // 구글 로그인 등 외부 앱에서 돌아오는 URL을 기존 앱 델리게이트 경로로 전달한다.
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts {
      forward(url: context.url)
    }
  }

  private func forward(url: URL) {
    let application = UIApplication.shared
    _ = application.delegate?.application?(application, open: url, options: [:])
  }
}
