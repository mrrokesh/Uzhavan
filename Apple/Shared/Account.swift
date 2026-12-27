import SwiftUI

struct Account: View {
  let login: (Session) -> Void
  enum Mode { case login, register, reset }
  @State private var mode = Mode.login
  @State private var role = roles[0]
  @State private var fields = [String: String]()
  @State private var password = ""
  @State private var message = ""
  @State private var busy = false
  @State private var agreed = false
  var action: String {
    switch mode {
    case .login: "Sign in"
    case .register: "Create account"
    case .reset: "Reset password"
    }
  }
  func field(_ label: String, _ key: String, _ keyboard: UIKeyboardType = .default) -> some View {
    TextField(LocalizedStringKey(label), text: $fields.field(key, fallback: ""))
      .keyboardType(keyboard)
      .textInputAutocapitalization(keyboard == .default ? .words : .never)
      .autocorrectionDisabled()
  }
  private let green = Palette.accent
  private let ink = Palette.ink
  private let canvas = Palette.paper
  @State private var showing = false
  @FocusState private var focus: String?

  var brand: some View {
    HStack(spacing: 10) {
      Image("BrandMark").resizable().scaledToFit()
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .accessibilityHidden(true)
      Text(title).minimumScaleFactor(0.72).lineLimit(1).font(
        .system(.title2, design: .serif, weight: .bold))
      Spacer()
      LanguagePicker(compact: true)
    }
  }

  func input<Content: View>(_ key: String, _ icon: String, @ViewBuilder content: () -> Content)
    -> some View
  {
    HStack(spacing: 12) {
      Image(systemName: icon).foregroundStyle(green).frame(width: 22)
      content().focused($focus, equals: key)
    }.padding(.horizontal, 16).frame(minHeight: 56)
      .background(focus == key ? Palette.soft : Color.white, in: RoundedRectangle(cornerRadius: 15))
      .shadow(color: ink.opacity(0.06), radius: 6, y: 2)
  }

  private struct LoginButton: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
      configuration.label.opacity(configuration.isPressed ? 0.78 : 1)
    }
  }
  var signIn: some View {
    ScrollView {
      VStack(spacing: 0) {
        VStack(spacing: 0) {
          brand.padding(.horizontal, 24).padding(.top, 14)
          Fields().frame(height: 178)
        }.background(Palette.sky)
        VStack(alignment: .leading, spacing: 20) {
          VStack(alignment: .leading, spacing: 6) {
            Text("Welcome back").font(.system(.largeTitle, design: .serif, weight: .bold))
            Text(
              LocalizedStringKey(
                roles.count == 1 ? "Buy directly from farms" : "For farmers and drivers")
            ).foregroundStyle(ink.opacity(0.72))
          }
          if roles.count > 1 {
            Picker("Role", selection: $role) {
              ForEach(roles, id: \.self) { Text(LocalizedStringKey($0.capitalized)).tag($0) }
            }.pickerStyle(.segmented)
          }
          VStack(alignment: .leading, spacing: 8) {
            Text("Email").font(.subheadline.bold())
            input("email", "envelope") {
              TextField(
                "Email", text: $fields.field("email"),
                prompt: Text(verbatim: "name@example.com").foregroundColor(ink.opacity(0.6))
              )
              .keyboardType(.emailAddress).textInputAutocapitalization(.never)
              .autocorrectionDisabled().textContentType(.username).submitLabel(.next)
              .accessibilityIdentifier("Email")
              .onSubmit { focus = "password" }
            }
            HStack {
              Text("Password").font(.subheadline.bold())
              Spacer()
              Button("Forgot password?") { mode = .reset }.font(.subheadline.weight(.semibold))
                .foregroundStyle(green)
            }.padding(.top, 8)
            input("password", "lock") {
              Group {
                if showing {
                  TextField("Password", text: $password).textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                } else {
                  SecureField(
                    "Password", text: $password,
                    prompt: Text("Password").foregroundColor(ink.opacity(0.6)))
                }
              }.textContentType(.password).submitLabel(.go).onSubmit {
                if canSubmit { submit(codeOnly: false) }
              }
              Button {
                showing.toggle()
              } label: {
                Image(systemName: showing ? "eye.slash" : "eye").frame(width: 36, height: 44)
              }
              .accessibilityLabel(
                Text(LocalizedStringKey(showing ? "Hide password" : "Show password")))
            }
          }
          Button {
            submit(codeOnly: false)
          } label: {
            HStack {
              if busy { ProgressView().tint(.white) }
              Text("Sign in").bold()
              Image(systemName: "arrow.right").font(.body.bold())
            }.frame(maxWidth: .infinity, minHeight: 56).foregroundStyle(.white)
              .background(canSubmit ? green : green.opacity(0.83), in: Capsule())
          }.buttonStyle(LoginButton()).disabled(!canSubmit)
          NavigationLink("By signing in you agree to the Terms of use") { Terms() }
            .font(.footnote).frame(maxWidth: .infinity)
          Button("Create account") { mode = .register }.font(.headline).frame(
            maxWidth: .infinity, minHeight: 48
          )
          .foregroundStyle(green).background(Palette.soft, in: Capsule())
        }.padding(.horizontal, 26).padding(.vertical, 26).frame(maxWidth: 540)
          .frame(maxWidth: .infinity).background(canvas, in: RoundedRectangle(cornerRadius: 32))
          .padding(.top, -22)
      }
    }.scrollDismissesKeyboard(.interactively).foregroundStyle(ink)
      .background(
        VStack(spacing: 0) {
          Palette.sky.frame(height: 180)
          canvas
        }.ignoresSafeArea())
  }
  var canSubmit: Bool {
    !busy && !password.isEmpty
      && !(fields["email"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var body: some View {
    NavigationStack {
      Group {
        if mode == .login { signIn } else { details }
      }
      .tint(green)
      .disabled(busy)
      .onChange(of: mode) {
        showing = false
        focus = nil
        password = ""
      }
      .alert(title, isPresented: Binding(get: { !message.isEmpty }, set: { _ in message = "" })) {
        Button("OK") {}
      } message: {
        Text(LocalizedStringKey(message))
      }
    }.preferredColorScheme(.light)
  }

  var details: some View {
    SheetContent {
      Section {
        VStack(spacing: 0) {
          brand.padding()
          Fields().frame(height: 95)
        }.background(Palette.sky).clipShape(RoundedRectangle(cornerRadius: 22))
      }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
      Section(LocalizedStringKey(action)) {
        field("Email", "email", .emailAddress).textContentType(.emailAddress)
        if mode != .login {
          Button("Send email code") { submit(codeOnly: true) }
          field("6-digit code", "emailCode", .numberPad).textContentType(.oneTimeCode)
        }
        SecureField("New password (8+ characters)", text: $password)
          .textContentType(mode == .login ? .password : .newPassword)
      }
      if mode == .register {
        Section("Your details") {
          if roles.count > 1 {
            Picker("Role", selection: $role) {
              ForEach(roles, id: \.self) { Text(LocalizedStringKey($0.capitalized)).tag($0) }
            }
          }
          field("Full name", "name")
          field("Phone", "phone", .phonePad)
          if role == "DRIVER" {
            field("Vehicle model", "truckName")
            field("Number plate", "plate")
            field("Capacity in tonnes", "capacityTons", .decimalPad)
            field("Standard fare (₹)", "price", .numberPad)
            Picker("Truck", selection: $fields.field("body", fallback: "Open body")) {
              Text("Open body").tag("Open body")
              Text("Closed body").tag("Closed body")
            }
          } else {
            field("District", "district")
            if role == "BUYER" {
              field("Business name", "business")
            } else {
              field("Farm name", "farmName")
              field("Village or town", "location")
            }
          }
        }
      }
      if mode == .register {
        Section {
          NavigationLink("Terms of use") { Terms() }
          Toggle("I agree to the Terms of use", isOn: $agreed)
        }
      }
      Section {
        if busy { ProgressView() }
        Button {
          submit(codeOnly: false)
        } label: {
          Text(LocalizedStringKey(action)).bold().frame(maxWidth: .infinity).padding(.vertical, 6)
        }.buttonStyle(.borderedProminent).disabled(password.isEmpty || (mode == .register && !agreed))
        Button("Back to sign in") { mode = .login }
      }
    }.scrollContentBackground(.hidden).background(canvas.ignoresSafeArea())
  }

  func submit(codeOnly: Bool) {
    focus = nil
    busy = true
    Task {
      defer { busy = false }
      do {
        let api = API()
        let email = fields["email", default: ""].trimmingCharacters(in: .whitespacesAndNewlines)
        if codeOnly {
          _ = try await api.send(
            mode == .reset ? "auth/password/forgot" : "auth/email/otp", ["email": email])
          message = "Check your email for a six-digit code."
          return
        }
        var body = ["email": email, "password": password]
        if mode == .reset {
          body["code"] = fields["emailCode"]
          _ = try await api.send("auth/password/reset", body)
          mode = .login
          message = "Password updated. Sign in again."
          return
        }
        if mode == .register {
          body.merge(fields) { old, _ in old }
          body["role"] = role
        }
        if mode == .login { body["appRole"] = role }
        let data = try await api.send(mode == .login ? "auth/login" : "auth/register", body)
        let session = try JSONDecoder().decode(Session.self, from: data)
        guard roles.contains(session.user.role) else {
          message =
            roles.count == 1
            ? "Use Uzhavan for farmer and driver accounts." : "Use Uzhavan Buy for buyer accounts."
          return
        }
        login(session)
      } catch { message = error.localizedDescription }
    }
  }
}
