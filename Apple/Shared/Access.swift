import LocalAuthentication
import Security
import SwiftUI

enum Vault {
  static var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Bundle.main.bundleIdentifier!,
      kSecAttrAccount as String: "session",
    ]
  }
  static func read() -> String? {
    var result: CFTypeRef?
    var q = query
    q[kSecReturnData as String] = true
    guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
      let data = result as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }
  static func save(_ token: String?) throws {
    let result = SecItemDelete(query as CFDictionary)
    guard result == errSecSuccess || result == errSecItemNotFound else {
      throw Failure("Could not clear the saved session.")
    }
    guard let token else { return }
    var q = query
    q[kSecValueData as String] = Data(token.utf8)
    q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else {
      throw Failure("Could not save your session.")
    }
  }
}
struct Configuration: Decodable {
  struct Support: Decodable {
    let email, phone: String
    let whatsapp, hours: String?
  }
  struct Update: Decodable {
    let action: String
    let storeUrl, releaseNotes: String?
  }
  let support: Support
  let update: Update
  static var path: String {
    "app/config?app=" + (roles.count == 1 ? "BUYER" : "PARTNER") + "&platform=IOS&version=1.0.0"
  }
}
struct Access: View {
  struct Identity: Decodable { let user: User }
  @AppStorage("lock") var lock = false
  @AppStorage("language", store: AppLanguage.preferences) var language = "en"
  @Environment(\.scenePhase) var phase
  @State private var session: Session?
  @State private var loading = true
  @State private var blocked = false
  @State private var message = ""
  @State private var update: Configuration.Update?
  var body: some View {
    Group {
      if let update, update.action != "ok" {
        VStack(spacing: 18) {
          Text("Update available").font(.title)
          if let notes = update.releaseNotes {
            Text(notes)
          } else {
            Text("Please update the app to continue.")
          }
          if let link = update.storeUrl, let url = URL(string: link), url.scheme == "https" {
            Link("Update", destination: url)
          }
          if update.action == "soft" { Button("Later") { self.update = nil } }
        }.padding()
      } else if loading {
        ProgressView()
      } else if blocked {
        VStack(spacing: 20) {
          Image(systemName: "lock.shield").font(.largeTitle)
          Text(LocalizedStringKey(message))
          Button("Unlock and reconnect") { Task { await restore() } }.buttonStyle(
            .borderedProminent)
          Button("Sign out", action: logout)
        }
      } else if let session {
        Dashboard(session: session, logout: logout)
      } else {
        Account { value in
          do {
            #if DEBUG
              if TestData.liveLogin { session = value; return }
            #endif
            try Vault.save(value.token)
            session = value
          } catch {
            message = error.localizedDescription
            blocked = true
          }
        }
      }
    }
    .environment(\.locale, Locale(identifier: language))
    .task { await restore() }
    .onChange(of: phase) { _, new in
      if new == .background && lock && session != nil {
        session = nil
        blocked = true
        message = "Account locked"
      }
    }
  }
  func logout() {
    do {
      try Vault.save(nil)
      lock = false
      session = nil
      blocked = false
      message = ""
    } catch {
      blocked = true
      message = error.localizedDescription
    }
  }
  func restore() async {
    loading = true
    defer { loading = false }
    #if DEBUG
      if TestData.liveLogin { return }
      if let role = TestData.role {
        if roles.contains(role) {
          session = Session(
            token: "fixture", user: User(name: "Sample", email: "test@example.invalid", role: role))
        }
        return
      }
    #endif
    Task {
      let config: Configuration? = try? await API().get(Configuration.path)
      update = config?.update
    }
    guard let token = Vault.read() else {
      blocked = false
      return
    }
    do {
      if lock {
        let ok = try await LAContext().evaluatePolicy(
          .deviceOwnerAuthentication, localizedReason: "Unlock Uzhavan")
        guard ok else { throw Failure("Unlock required") }
      }
      let result: Identity = try await API(token: token).get("auth/me")
      guard roles.contains(result.user.role) else {
        logout()
        return
      }
      session = Session(token: token, user: result.user)
      blocked = false
    } catch URLError.userAuthenticationRequired { logout() } catch {
      blocked = true
      message = error.localizedDescription
    }
  }
}

enum AppLanguage: String, CaseIterable, Identifiable {
  static let preferences: UserDefaults = {
    #if DEBUG
      if TestData.liveLogin || TestData.role != nil, let isolated = UserDefaults(suiteName: "UzhavanUITests") {
        isolated.set(ProcessInfo.processInfo.environment["UZ_LANGUAGE"] ?? "en", forKey: "language")
        return isolated
      }
    #endif
    return .standard
  }()
  case english = "en"
  case tamil = "ta"
  case tanglish = "ta-Latn"
  var id: String { rawValue }
  var name: String {
    switch self {
    case .english: "English"
    case .tamil: "தமிழ்"
    case .tanglish: "Tanglish"
    }
  }
}

struct LanguagePicker: View {
  @AppStorage("language", store: AppLanguage.preferences) private var code = "en"
  var compact = false
  var options: some View {
    Picker("Language", selection: $code) {
      ForEach(AppLanguage.allCases) { language in
        Text(verbatim: language.name).tag(language.rawValue)
      }
    }
  }
  var body: some View {
    if compact {
      Menu {
        options
      } label: {
        HStack(spacing: 5) {
          Image(systemName: "globe")
          Text(verbatim: (AppLanguage(rawValue: code) ?? .english).name)
          Image(systemName: "chevron.down").font(.caption2.bold())
        }.font(.subheadline.weight(.medium)).padding(.horizontal, 11).padding(.vertical, 9)
          .background(.white, in: Capsule()).frame(minHeight: 44)
      }.accessibilityIdentifier("languageMenu")
    } else {
      options.accessibilityIdentifier("accountLanguage")
    }
  }
}

extension Locale {
  func appText(_ key: String, _ args: CVarArg...) -> String {
    let language =
      AppLanguage(rawValue: identifier.replacingOccurrences(of: "_", with: "-")) ?? .english
    let bundle = Bundle.main.path(forResource: language.rawValue, ofType: "lproj").flatMap(
      Bundle.init(path:))
    let format = bundle?.localizedString(forKey: key, value: key, table: nil) ?? key
    return args.isEmpty ? format : String(format: format, arguments: args)
  }
  func statusName(_ value: String) -> String {
    appText(value.replacingOccurrences(of: "_", with: " ").capitalized)
  }
}
