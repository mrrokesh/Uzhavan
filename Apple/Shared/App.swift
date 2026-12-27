import SwiftUI

#if BUYER
  let title = "Uzhavan Buy"
  let roles = ["BUYER"]
#else
  let title = "Uzhavan"
  let roles = ["FARMER", "DRIVER"]
#endif

struct User: Decodable {
  let name, email, role: String
}
struct Session: Decodable {
  let token: String
  let user: User
}
struct Failure: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

struct API {
  static let base = "https://uzhavan.host.rokeshcloud.com/api/"
  var token: String?
  func send(_ path: String, _ body: [String: Any]? = nil, method: String? = nil) async throws
    -> Data
  {
    #if DEBUG
      if let role = TestData.role {
        return try TestData.response(path, role, method ?? (body == nil ? "GET" : "POST"), body)
      }
    #endif
    guard let url = URL(string: Self.base + path) else { throw URLError(.badURL) }
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
    request.httpMethod = method ?? (body == nil ? "GET" : "POST")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    if let body {
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
      if (response as? HTTPURLResponse)?.statusCode == 401 && path == "auth/me" {
        throw URLError(.userAuthenticationRequired)
      }
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
      let issues = json?["issues"] as? [[String: Any]]
      throw Failure(
        issues?.first?["message"] as? String ?? json?["error"] as? String
          ?? "Service unavailable. Try again later.")
    }
    return data
  }
  @MainActor func get<T: Decodable>(_ path: String) async throws -> T {
    try await JSONDecoder().decode(T.self, from: send(path))
  }
}

@main
struct HarvestApp: App {
  @UIApplicationDelegateAdaptor(PushDelegate.self) var delegate
  var body: some Scene {
    WindowGroup {
      Access()
        .tint(Palette.accent).preferredColorScheme(.light).fontDesign(.rounded)
    }
  }
}

struct Dashboard: View {
  @ObservedObject var push = PushDelegate.sharedState
  let session: Session
  let logout: () -> Void
  var api: API { API(token: session.token) }
  var body: some View {
    TabView {
      if session.user.role == "DRIVER" {
        Feed(api: api, path: "driver/jobs", name: "Jobs").tabItem {
          Label("Jobs", systemImage: "truck.box")
        }
        Feed(api: api, path: "driver/trips", name: "Trips").tabItem {
          Label("Trips", systemImage: "map")
        }
      } else {
        let prefix = session.user.role == "BUYER" ? "" : "farmer/"
        let name = prefix.isEmpty ? "Market" : "Listings"
        Feed(api: api, path: prefix + "crops", name: name).tabItem {
          Label(LocalizedStringKey(name), systemImage: prefix.isEmpty ? "basket.fill" : "leaf.fill")
        }
        Feed(api: api, path: prefix + "requests", name: "Requests").tabItem {
          Label("Requests", systemImage: "tray")
        }
        Feed(api: api, path: prefix + "orders", name: "Orders").tabItem {
          Label("Orders", systemImage: "shippingbox")
        }
      }
      NavigationStack {
        SheetContent {
          Section { ProfileCard(user: session.user) }.listRowBackground(Color.clear).listRowInsets(
            EdgeInsets())
          if session.user.role == "DRIVER" { Availability(api: api) }
          AccountTools(api: api, role: session.user.role)
          Button(
            "Sign out", role: .destructive,
            action: {
              push.stop(api)
              logout()
            })
          NavigationLink("Delete account") { DeleteAccount(api: api, done: logout) }
            .foregroundStyle(.red)
        }.navigationTitle("Account")
      }.tabItem { Label("Account", systemImage: "person.crop.circle.fill") }
    }.task {
      if UserDefaults.standard.bool(forKey: "pushEnabled") && api.token != "fixture" {
        try? await push.enable(api)
      }
    }
    .sheet(isPresented: $push.openInbox) {
      NavigationStack { Inbox(api: api, path: "notifications") }
    }
  }
}

extension Binding where Value == [String: String] {
  func field(_ key: String, fallback: String = "") -> Binding<String> {
    Binding<String>(get: { wrappedValue[key] ?? fallback }, set: { wrappedValue[key] = $0 })
  }
}
