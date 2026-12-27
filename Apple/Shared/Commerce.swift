import MapKit
import SwiftUI
import WebKit

struct Payment: Decodable, Identifiable {
  let paymentId, orderId, currency, keyId, mode: String
  let amountPaise: Int
  var id: String { paymentId }
}
struct Pay: View {
  @Environment(\.locale) private var locale
  let api: API
  let purpose: String
  let reference: String?
  let amount: Int
  @State private var payment: Payment?
  @State private var paid = false
  var body: some View {
    if paid {
      Label("Payment verified", systemImage: "checkmark.circle")
    } else {
      Submit(
        label: locale.appText("Pay ₹%@", String(format: "%.2f", Double(amount) / 100)),
        confirm: true
      ) {
        var body = ["purpose": purpose]
        body["referenceId"] = reference
        let result = try await JSONDecoder().decode(
          Payment.self, from: api.send("payments/start", body))
        guard result.amountPaise == amount, result.currency == "INR" else {
          throw Failure("Price changed. Refresh before paying.")
        }
        payment = result
      }.sheet(item: $payment) { value in Checkout(api: api, payment: value, paid: $paid) }
    }
  }
}
struct Plus: View {
  struct Config: Decodable {
    struct Plan: Decodable { let amountPaise, months: Int }
    let enabled: Bool
    let plus: Plan
  }
  let api: API
  var body: some View {
    SheetContent {
      Remote(api: api, path: "payments/config") { (config: Config) in
        Text("Uzhavan Plus · \(config.plus.months) months")
        if config.enabled {
          Pay(
            api: api, purpose: "PLUS_SUBSCRIPTION", reference: nil, amount: config.plus.amountPaise)
        } else {
          Text("Payments unavailable")
        }
      }
    }.navigationTitle("Uzhavan Plus")
  }
}
struct Checkout: View {
  let api: API
  let payment: Payment
  @Binding var paid: Bool
  @Environment(\.dismiss) var dismiss
  @State private var error = ""
  @State private var busy = false
  var body: some View {
    NavigationStack {
      VStack {
        Text("\(payment.mode) · ₹\(Double(payment.amountPaise)/100,specifier:"%.2f")").bold()
        if busy {
          ProgressView("Verifying payment")
        } else if !error.isEmpty {
          Text(LocalizedStringKey(error)).padding()
        } else if api.token == "fixture" {
          Text("Offline test checkout")
        } else {
          Provider(payment: payment) { result in
            guard !busy else { return }
            guard let order = result["razorpay_order_id"], order == payment.orderId,
              let id = result["razorpay_payment_id"], let signature = result["razorpay_signature"]
            else {
              error = "Checkout closed. Check your order before retrying."
              return
            }
            busy = true
            Task {
              defer { busy = false }
              do {
                _ = try await api.send(
                  "payments/confirm",
                  ["razorpayOrderId": order, "razorpayPaymentId": id, "signature": signature])
                paid = true
                dismiss()
              } catch {
                self.error = error.localizedDescription + " Check your order before retrying."
              }
            }
          }
        }
      }.navigationTitle("Razorpay").navigationBarTitleDisplayMode(.inline).toolbar {
        Button("Close") { dismiss() }.disabled(busy)
      }
    }.interactiveDismissDisabled(busy)
  }
}
// Only the payment provider's checkout runs in WebKit. Card details never enter Swift.
struct Provider: UIViewRepresentable {
  let payment: Payment
  let receive: ([String: String]) -> Void
  class Bridge: NSObject, WKScriptMessageHandler {
    let callback: ([String: String]) -> Void
    init(_ callback: @escaping ([String: String]) -> Void) { self.callback = callback }
    func userContentController(
      _ controller: WKUserContentController, didReceive message: WKScriptMessage
    ) {
      guard message.frameInfo.isMainFrame,
        message.frameInfo.securityOrigin.host == "checkout.razorpay.com"
      else { return }
      callback(message.body as? [String: String] ?? [:])
    }
  }
  func makeCoordinator() -> Bridge { Bridge(receive) }
  func makeUIView(context: Context) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    config.userContentController.add(context.coordinator, name: "checkout")
    let web = WKWebView(frame: .zero, configuration: config)
    let options: [String: Any] = [
      "key": payment.keyId, "order_id": payment.orderId, "currency": payment.currency,
      "amount": payment.amountPaise, "name": title,
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: options) else { return web }
    let html = """
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <script>function send(r){window.webkit.messageHandlers.checkout.postMessage(r)}</script>
      <script src="https://checkout.razorpay.com/v1/checkout.js" onerror="send({})"></script>
      <script>const opts=JSON.parse(atob('\(data.base64EncodedString())'));opts.handler=send;
      opts.modal={ondismiss:()=>send({})};new Razorpay(opts).open();</script>
      """
    web.loadHTMLString(html, baseURL: URL(string: "https://checkout.razorpay.com"))
    return web
  }
  func updateUIView(_ uiView: WKWebView, context: Context) {}
}
struct OrderTools: View {
  @Environment(\.locale) private var locale
  struct Order: Decodable {
    struct Booking: Decodable { let id, status: String }
    let paidAt: String?
    let booking: Booking?
    let transport, status, destination: String
    let totalPayable, quantityKg, platformFee, value: Int
  }
  let api: API
  let id: String
  @State private var destination = ""
  @State private var version = 0
  var body: some View {
    Remote(api: api, path: "orders/" + id, poll: true) { (order: Order) in
      LabeledContent("Goods", value: "₹\(order.value)")
      LabeledContent("Platform fee", value: "₹\(order.platformFee)")
      if order.paidAt == nil {
        Pay(api: api, purpose: "CROP_ORDER", reference: id, amount: order.totalPayable * 100)
      } else if let b = order.booking, b.status != "CANCELLED" {
        NavigationLink("Track truck") { Tracking(api: api, id: b.id) }
      } else if order.status != "DELIVERED" {
        Text(
          LocalizedStringKey(order.transport == "PRIVATE" ? "Private transport" : "Truck delivery"))
        TextField("Delivery address", text: $destination, prompt: Text(order.destination))
        Submit(label: "Update destination") {
          _ = try await api.send("orders/" + id, ["destination": destination], method: "PATCH")
          version += 1
        }.disabled(destination.count < 3)
        Submit(
          label: order.transport == "BOOK" ? "Use private transport" : "Use truck service",
          confirm: true
        ) {
          _ = try await api.send(
            "orders/" + id, ["transport": order.transport == "BOOK" ? "PRIVATE" : "BOOK"],
            method: "PATCH")
          version += 1
        }
        if order.transport == "BOOK" {
          NavigationLink("Nearby trucks") { Trucks(api: api, order: id, kg: order.quantityKg) }
        }
      }
    }.id(version)
  }
}
struct Trucks: View {
  @Environment(\.locale) private var locale
  struct Truck: Decodable, Identifiable {
    struct Driver: Decodable {
      let id, name: String
      let rating: Double
      let verified: Bool
    }
    let id, name, body, plate: String
    let capacityKg, etaMin, price: Int
    let tooSmall: Bool?
    let reason: String?
    let driver: Driver?
  }
  struct Fare: Decodable { let baseFare, loadingFee, protectionFee, total: Int }
  struct Booking: Decodable, Identifiable, Hashable { let id: String }
  let api: API
  let order: String
  let kg: Int
  @State private var booking: Booking?
  var body: some View {
    SheetContent {
      Remote(api: api, path: "trucks?loadKg=\(kg)") { (rows: [Truck]) in
        if rows.isEmpty { Text("No trucks available") }
        ForEach(rows) { truck in
          DisclosureGroup(truck.name + " · \(truck.capacityKg) kg") {
            Text(truck.plate + " · " + locale.appText(truck.body))
            Text("Arrival in \(truck.etaMin) min")
            if let driver = truck.driver {
              Text(driver.name + " · " + String(format: "%.1f ★", driver.rating))
              Reputation(api: api, subject: "DRIVER", id: driver.id)
            }
            if truck.tooSmall == true || truck.capacityKg < kg {
              Text(truck.reason ?? locale.appText("Insufficient capacity"))
            } else {
              Remote(api: api, path: "bookings/quote/fare?truckId=" + truck.id) { (fare: Fare) in
                LabeledContent("Base fare", value: "₹\(fare.baseFare)")
                LabeledContent("Loading", value: "₹\(fare.loadingFee)")
                LabeledContent("Protection", value: "₹\(fare.protectionFee)")
                Submit(label: locale.appText("Book truck · ₹%lld", fare.total), confirm: true) {
                  booking = try await JSONDecoder().decode(
                    Booking.self,
                    from: api.send("bookings", ["orderId": order, "truckId": truck.id]))
                }
              }
            }
          }
        }
      }
    }.navigationTitle("Nearby trucks")
      .navigationDestination(item: $booking) { Tracking(api: api, id: $0.id) }
  }
}
struct Directions: View {
  let place: String
  var body: some View {
    if let encoded = place.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
      let url = URL(string: "https://maps.apple.com/?daddr=" + encoded)
    {
      Link(destination: url) { Label(place, systemImage: "map") }
    }
  }
}
struct Tracking: View {
  @Environment(\.locale) private var locale
  struct Trip: Decodable {
    struct Event: Decodable, Identifiable {
      let id, status, createdAt: String
      let note: String?
    }
    struct Driver: Decodable {
      struct User: Decodable { let phone: String }
      let name: String
      let user: User?
    }
    let status, code, pickup, destination: String
    let total: Int
    let proofReceivedBy: String?
    let driver: Driver?
    let events: [Event]?
  }
  let api: API
  let id: String
  @State private var version = 0
  var body: some View {
    SheetContent {
      Remote(api: api, path: "bookings/" + id, poll: true) { (trip: Trip) in
        Overview(
          label: "Track truck", value: trip.code + " · " + locale.statusName(trip.status),
          icon: "truck.box.fill")
        LabeledContent("Trip fare", value: "₹\(trip.total)")
        ShareLink(
          item: "Uzhavan delivery " + trip.code + " · " + locale.statusName(trip.status) + " · "
            + trip.pickup + " → "
            + trip.destination
        ) { Label("Share delivery", systemImage: "square.and.arrow.up") }
        Directions(place: trip.pickup)
        Directions(place: trip.destination)
        if let driver = trip.driver {
          Text(driver.name)
          if let number = driver.user?.phone,
            let url = URL(string: "tel:" + number.filter { $0.isNumber || $0 == "+" })
          {
            Link(number, destination: url)
          }
        }
        if trip.status == "PENDING" {
          Pay(api: api, purpose: "TRUCK_BOOKING", reference: id, amount: trip.total * 100)
        }
        if ["PENDING", "PAID"].contains(trip.status) {
          Submit(label: "Cancel booking", confirm: true) {
            _ = try await api.send("bookings/" + id + "/cancel", [:])
            version += 1
          }
        }
        if let proof = trip.proofReceivedBy { Text("Received by \(proof)") }
        ForEach(trip.events ?? []) { event in
          VStack(alignment: .leading) {
            Text(event.note ?? locale.statusName(event.status))
            if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(
              event.createdAt)
            {
              Text(date, format: .dateTime.day().month().hour().minute()).font(.caption)
                .foregroundStyle(.secondary)
            } else {
              Text(event.createdAt).font(.caption)
            }
          }
        }
      }.id(version)
    }.navigationTitle("Track truck")
  }
}
struct Reputation: View {
  struct Ratings: Decodable {
    struct Review: Decodable, Identifiable {
      let id, author, product: String
      let comment: String?
      let stars: Int
    }
    let count: Int
    let rating: Double?
    let reviews: [Review]
  }
  let api: API
  let subject, id: String
  var body: some View {
    NavigationLink("Ratings and reviews") {
      SheetContent {
        Remote(api: api, path: "reviews/" + subject + "/" + id) { (ratings: Ratings) in
          Text("\(ratings.rating ?? 0,specifier:"%.1f") ★ · \(ratings.count) reviews")
          ForEach(ratings.reviews) { row in
            VStack(alignment: .leading) {
              Text(row.author + " · " + row.product)
              Text(String(repeating: "★", count: max(0, min(5, row.stars))))
              Text(row.comment ?? "")
            }
          }
        }
      }.navigationTitle("Reviews")
    }
  }
}
struct Reviews: View {
  struct Options: Decodable {
    struct Subject: Decodable, Identifiable {
      struct Existing: Decodable {
        let stars: Int
        let comment: String?
      }
      let id, name, subject: String
      let existing: Existing?
    }
    let subjects: [Subject]
    let canReview: Bool
  }
  let api: API
  let order: String
  @State private var stars = 5
  @State private var comment = ""
  @State private var version = 0
  var body: some View {
    SheetContent {
      Remote(api: api, path: "orders/" + order + "/reviews") { (options: Options) in
        ForEach(options.subjects) { entry in
          Section(entry.name) {
            if let existing = entry.existing {
              Text("\(existing.stars) ★ " + (existing.comment ?? ""))
            }
            if options.canReview {
              Stepper("\(stars) stars", value: $stars, in: 1...5)
              TextField("Comment", text: $comment)
              Submit(label: "Submit review", confirm: true) {
                _ = try await api.send(
                  "orders/" + order + "/reviews",
                  ["subject": entry.subject, "stars": stars, "comment": comment])
                comment = ""
                version += 1
              }
            }
          }
        }
      }.id(version)
    }.navigationTitle("Order reviews")
  }
}
