import SwiftUI
import UserNotifications

@MainActor
final class PushDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  static let sharedState = PushState()
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return true
  }
  func application(
    _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let device = deviceToken.map { String(format: "%02x", $0) }.joined()
    Task { await Self.sharedState.register(device) }
  }
  func application(
    _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    Self.sharedState.message = error.localizedDescription
  }
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    await MainActor.run { Self.sharedState.openInbox = true }
  }
}
@MainActor final class PushState: ObservableObject {
  struct Registration: Decodable {
    struct Payload: Decodable { let expoPushToken: String }
    let data: Payload
  }
  @Published var message = ""
  @Published var openInbox = false
  private var api: API?
  private var token: String? {
    get { UserDefaults.standard.string(forKey: "pushToken") }
    set { UserDefaults.standard.set(newValue, forKey: "pushToken") }
  }
  func enable(_ api: API) async throws {
    guard api.token != "fixture" else { throw Failure("Notifications disabled for local tests") }
    guard
      try await UNUserNotificationCenter.current().requestAuthorization(options: [
        .alert, .sound, .badge,
      ])
    else { throw Failure("Allow notifications in Settings first.") }
    self.api = api
    UIApplication.shared.registerForRemoteNotifications()
  }
  func register(_ device: String) async {
    guard let api else { return }
    do {
      let defaults = UserDefaults.standard
      let id = defaults.string(forKey: "installation") ?? UUID().uuidString.lowercased()
      defaults.set(id, forKey: "installation")
      #if DEBUG
        let development = true
      #else
        let development = false
      #endif
      let body: [String: Any] = [
        "type": "apns", "deviceId": id, "development": development,
        "appId": Bundle.main.bundleIdentifier!, "deviceToken": device,
        "projectId": "38fba8ba-6220-4aab-9a73-acd311b46a55",
      ]
      var request = URLRequest(
        url: URL(string: "https://exp.host/--/api/v2/push/getExpoPushToken")!)
      request.httpMethod = "POST"
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
      let (data, _) = try await URLSession.shared.data(for: request)
      let expo = try JSONDecoder().decode(Registration.self, from: data).data.expoPushToken
      guard self.api?.token == api.token else { return }
      _ = try await api.send(
        "me/push-token",
        ["token": expo, "platform": "IOS", "app": roles.count == 1 ? "BUYER" : "PARTNER"],
        method: "PUT")
      token = expo
      defaults.set(true, forKey: "pushEnabled")
      message = "Notifications enabled"
    } catch { message = error.localizedDescription }
  }
  func stop(_ api: API) {
    guard api.token != "fixture" else { return }
    self.api = nil
    UIApplication.shared.unregisterForRemoteNotifications()
    UserDefaults.standard.set(false, forKey: "pushEnabled")
    message = ""
    if let token, let encoded = token.addingPercentEncoding(withAllowedCharacters: .alphanumerics) {
      self.token = nil
      Task { _ = try? await api.send("me/push-token/" + encoded, method: "DELETE") }
    }
  }
}
struct PushControl: View {
  let api: API
  @ObservedObject var push = PushDelegate.sharedState
  @AppStorage("pushEnabled") var enabled = false
  var body: some View {
    if enabled {
      Button("Disable notifications") { push.stop(api) }
    } else {
      Submit(label: "Enable notifications") { try await push.enable(api) }
    }
    if !push.message.isEmpty { Text(LocalizedStringKey(push.message)) }
  }
}
