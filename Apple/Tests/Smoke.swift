import XCTest

final class Smoke: XCTestCase {
  @MainActor func checkApp(_ bundle: String, partner: Bool) {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: bundle)
    app.launchEnvironment["UZHAVAN_FIXTURE"] = "SIGNED_OUT"
    app.launch()
    XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 8))
    XCTAssertFalse(app.buttons["Sign in"].isEnabled)
    app.buttons["Create account"].tap()
    XCTAssertTrue(app.buttons["Send email code"].waitForExistence(timeout: 3))
    XCTAssertEqual(app.staticTexts["Role"].exists, partner)
    let form = XCTAttachment(screenshot: app.screenshot())
    form.name = partner ? "Partner registration" : "Buyer registration"
    form.lifetime = .keepAlways
    add(form)
    app.swipeUp()
    app.buttons["Back to sign in"].tap()
    app.buttons["Forgot password?"].tap()
    XCTAssertTrue(app.buttons["Reset password"].waitForExistence(timeout: 3))
    app.terminate()
  }
  @MainActor func testPartner() { checkApp("com.uzhavan.app", partner: true) }
  @MainActor func testBuyer() { checkApp("com.uzhavan.buy", partner: false) }
}

@MainActor
final class Workflows: XCTestCase {
  func launch(_ role: String) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication(
      bundleIdentifier: role == "BUYER" ? "com.uzhavan.buy" : "com.uzhavan.app")
    app.launchEnvironment["UZHAVAN_FIXTURE"] = role
    app.launch()
    return app
  }
  func tap(_ app: XCUIApplication, _ name: String) {
    let button = app.buttons[name]
    XCTAssertTrue(button.waitForExistence(timeout: 6), name)
    button.tap()
  }
  func testBuyerBooking() {
    let app = launch("BUYER")
    tap(app, "Orders")
    tap(app, "record-o")
    tap(app, "Nearby trucks")
    tap(app, "Test Lorry · 2000 kg")
    tap(app, "Book truck · ₹1250")
    app.sheets.buttons["Book truck · ₹1250"].tap()
    XCTAssertTrue(app.staticTexts["TRIP-01 · Accepted"].waitForExistence(timeout: 5))
  }
  func testSafetyControls() {
    let app = launch("BUYER")
    tap(app, "record-c")
    XCTAssertTrue(app.buttons["Farm profile"].waitForExistence(timeout: 6))
    app.swipeUp()
    tap(app, "Report or block")
    XCTAssertTrue(app.buttons["Block this person"].waitForExistence(timeout: 4))
    app.terminate()
    app.launch()
    tap(app, "Account")
    XCTAssertFalse(app.buttons["Uzhavan Plus"].exists)
    for _ in 0..<4 where !app.buttons["Delete account"].isHittable { app.swipeUp() }
    tap(app, "Delete account")
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 4))
  }
  func testBuyerMarket() {
    let app = launch("BUYER")
    tap(app, "Filters")
    tap(app, "Apply")
    tap(app, "record-c")
    XCTAssertTrue(app.buttons["Farm profile"].waitForExistence(timeout: 4))
    app.swipeUp()
    let quantity = app.textFields["Quantity in kg (min 10)"]
    quantity.tap()
    quantity.typeText("12")
    tap(app, "Request 12 kg")
    app.alerts.buttons["Request 12 kg"].tap()
    XCTAssertTrue(app.buttons["record-c"].waitForExistence(timeout: 5))
  }
  func testFarmer() {
    let app = launch("FARMER")
    tap(app, "record-c")
    tap(app, "Edit listing")
    XCTAssertTrue(app.textFields["Crop name"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.textFields["Crop name"].value as? String, "Turmeric")
    app.swipeUp()
    tap(app, "Save changes")
    XCTAssertTrue(app.buttons["Edit listing"].waitForExistence(timeout: 4))
  }
  func testFarmerAccount() {
    let app = launch("FARMER")
    tap(app, "Account")
    tap(app, "Payouts")
    XCTAssertTrue(app.secureTextFields["Account number"].waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()
    tap(app, "Verification")
    XCTAssertTrue(app.textFields["Farmer card number"].waitForExistence(timeout: 5))
  }
  func testDriver() {
    let app = launch("DRIVER")
    tap(app, "record-j")
    tap(app, "Accept job")
    app.alerts.buttons["Accept job"].tap()
    XCTAssertTrue(app.buttons["record-j"].waitForExistence(timeout: 5))
    tap(app, "Trips")
    tap(app, "record-j")
    XCTAssertTrue(app.buttons["Arrived at pickup"].waitForExistence(timeout: 4))
  }
  func testMessages() {
    let app = launch("BUYER")
    tap(app, "Account")
    tap(app, "Messages")
    tap(app, "Sample Farm")
    XCTAssertTrue(app.staticTexts["Sample message"].waitForExistence(timeout: 5))
  }
}

extension Workflows {
  func testFarmerPricing() {
    let app = launch("FARMER")
    tap(app, "Requests")
    tap(app, "record-r")
    let price = app.textFields["Final ₹/kg"]
    XCTAssertTrue(price.waitForExistence(timeout: 5))
    price.tap()
    price.typeText("55")
    tap(app, "Accept at ₹55/kg")
    app.alerts.buttons["Accept at ₹55/kg"].tap()
    XCTAssertTrue(app.buttons["record-r"].waitForExistence(timeout: 5))
  }
  func testDriverBusiness() {
    let app = launch("DRIVER")
    tap(app, "Account")
    tap(app, "Truck and earnings")
    XCTAssertTrue(app.textFields["Vehicle model"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.textFields["Vehicle model"].value as? String, "Test Lorry")
  }
  func testSupport() {
    let app = launch("BUYER")
    tap(app, "Account")
    app.swipeUp()
    tap(app, "Help and support")
    tap(app, "My tickets")
    tap(app, "New ticket")
    XCTAssertTrue(app.textFields["Subject"].waitForExistence(timeout: 5))
  }
  func testAssistant() {
    let app = launch("FARMER")
    tap(app, "Account")
    app.swipeUp()
    tap(app, "Ask Uzhavan")
    let field = app.textFields["Write a message"]
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.tap()
    field.typeText("Orders")
    tap(app, "Send")
    XCTAssertTrue(app.staticTexts["Local response"].waitForExistence(timeout: 5))
  }
}

@MainActor
final class Languages: XCTestCase {
  func check(_ bundle: String) {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: bundle)
    app.launchEnvironment["UZHAVAN_FIXTURE"] = "SIGNED_OUT"
    app.launch()
    let picker = app.buttons["languageMenu"]
    for (name, button) in [("தமிழ்", "உள்நுழை"), ("Tanglish", "Ul nuzhai"), ("English", "Sign in")] {
      XCTAssertTrue(picker.waitForExistence(timeout: 5))
      picker.tap()
      let option = app.buttons[name].firstMatch
      XCTAssertTrue(option.waitForExistence(timeout: 3), name)
      option.tap()
      XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 4), button)
    }
  }
  func testBuyerLanguages() { check("com.uzhavan.buy") }
  func testPartnerLanguages() { check("com.uzhavan.app") }
  func testTamilAccount() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.uzhavan.app")
    app.launchEnvironment = ["UZHAVAN_FIXTURE": "FARMER", "UZ_LANGUAGE": "ta"]
    app.launch()
    let tab = app.buttons["கணக்கு"]
    XCTAssertTrue(tab.waitForExistence(timeout: 6))
    tab.tap()
    app.buttons["பண வரவுகள்"].tap()
    XCTAssertTrue(app.secureTextFields["கணக்கு எண்"].waitForExistence(timeout: 4))
    app.navigationBars.buttons.firstMatch.tap()
    app.buttons["சரிபார்ப்பு"].tap()
    XCTAssertTrue(app.textFields["விவசாயி அட்டை எண்"].waitForExistence(timeout: 4))
  }
  func testTanglishMarket() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.uzhavan.buy")
    app.launchEnvironment = ["UZHAVAN_FIXTURE": "BUYER", "UZ_LANGUAGE": "ta-Latn"]
    app.launch()
    let filter = app.buttons["Vadikattigal"]
    XCTAssertTrue(filter.waitForExistence(timeout: 6))
    filter.tap()
    app.buttons["Payanpaduthu"].tap()
    app.buttons["record-c"].tap()
    app.swipeUp()
    XCTAssertTrue(app.buttons["0 kilo ketkavum"].waitForExistence(timeout: 5))
  }
}

extension Languages {
  func testAccountLanguageMenu() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.uzhavan.app")
    app.launchEnvironment = ["UZHAVAN_FIXTURE": "FARMER", "UZ_LANGUAGE": "ta"]
    app.launch()
    XCTAssertTrue(app.buttons["கணக்கு"].waitForExistence(timeout: 6))
    app.buttons["கணக்கு"].tap()
    app.swipeUp()
    let picker = app.buttons["accountLanguage"]
    XCTAssertTrue(picker.waitForExistence(timeout: 4))
    picker.tap()
    XCTAssertTrue(app.buttons["English"].waitForExistence(timeout: 4))
    app.buttons["Tanglish"].tap()
    XCTAssertTrue(app.buttons["Kanakku"].waitForExistence(timeout: 5))
    app.buttons["accountLanguage"].tap()
    app.buttons["English"].tap()
    XCTAssertTrue(app.buttons["Account"].waitForExistence(timeout: 5))
  }
}

// Opt in only with a dedicated shared login supplied to the test runner.
@MainActor
final class LiveLogin: XCTestCase {
  func credentials() throws -> (String, String) {
    let env = ProcessInfo.processInfo.environment
    guard let email = env["UZ_EMAIL"], let password = env["UZ_PASSWORD"], !password.isEmpty else {
      throw XCTSkip("Live credentials unavailable")
    }
    return (email, password)
  }

  func testAdmin() async throws {
    let (email, password) = try credentials()
    let base = URL(string: "https://uzhavan.host.rokeshcloud.com/api/")!
    let client = URLSession(configuration: .ephemeral)
    var request = URLRequest(url: base.appendingPathComponent("auth/login"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONEncoder().encode(["email":email, "password":password])
    let (data, response) = try await client.data(for: request)
    XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
    struct Login: Decodable { let token: String }
    let login = try JSONDecoder().decode(Login.self, from: data)
    var me = URLRequest(url: base.appendingPathComponent("admin/me"))
    me.setValue("Bearer " + login.token, forHTTPHeaderField: "Authorization")
    let (body, status) = try await client.data(for: me)
    XCTAssertEqual((status as? HTTPURLResponse)?.statusCode, 200)
    struct Staff: Decodable { let isAdmin: Bool; let email: String }
    let staff = try JSONDecoder().decode(Staff.self, from: body)
    XCTAssertTrue(staff.isAdmin && staff.email == email)
  }

  func check(_ role: String, tab: String) throws {
    continueAfterFailure = false
    let (email, password) = try credentials()
    let app = XCUIApplication(bundleIdentifier: role == "Buyer" ? "com.uzhavan.buy" : "com.uzhavan.app")
    app.launchEnvironment["UZ_LIVE_LOGIN"] = "1"
    app.launch()
    defer { app.terminate() }
    let field = app.textFields["Email"]
    XCTAssertTrue(field.waitForExistence(timeout: 12))
    if role != "Buyer" { app.segmentedControls.buttons[role].tap() }
    field.tap()
    field.typeText(email)
    let secure = app.secureTextFields.firstMatch
    secure.tap()
    secure.typeText(password)
    secure.typeText("\n")
    XCTAssertTrue(app.tabBars.buttons[tab].waitForExistence(timeout: 25))
    XCTAssertTrue(app.staticTexts[tab].waitForExistence(timeout: 12))
    let account = app.tabBars.buttons["Account"]
    for _ in 0..<3 {
      account.tap()
      if app.buttons["Sign out"].waitForExistence(timeout: 3) || account.isSelected { break }
    }
    XCTAssertTrue(account.isSelected)
    let profile = app.descendants(matching: .any)
    XCTAssertTrue(profile.matching(NSPredicate(format: "label CONTAINS[c] %@", role))
      .firstMatch.waitForExistence(timeout: 6))
    XCTAssertTrue(profile.matching(NSPredicate(
      format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", email, email))
      .firstMatch.waitForExistence(timeout: 6))
  }
  func testBuyer() throws { try check("Buyer", tab:"Market") }
  func testFarmer() throws { try check("Farmer", tab:"Listings") }
  func testDriver() throws { try check("Driver", tab:"Jobs") }
}
