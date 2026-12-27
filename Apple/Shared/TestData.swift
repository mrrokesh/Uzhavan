#if DEBUG
  import Foundation
  // These records exist only for explicitly launched UI tests. Missing routes fail closed.
  enum TestData {
    static var liveLogin: Bool { ProcessInfo.processInfo.environment["UZ_LIVE_LOGIN"] == "1" }
    static var role: String? { ProcessInfo.processInfo.environment["UZHAVAN_FIXTURE"] }
    static func response(_ url: String, _ role: String, _ method: String, _ body: [String: Any]?)
      throws -> Data
    {
      let path = String(url.prefix { $0 != "?" })
      let farm = ["id": "f", "name": "Sample Farm", "district": "Erode", "location": "Erode"]
      let crop: [String: Any] = [
        "id": "c", "title": "Turmeric", "pricePerKg": 50, "status": "ready", "farm": farm,
        "expectedKg": 250, "minOrderKg": 10, "category": "Spices", "grade": "A",
        "about": "Fresh turmeric crop", "harvestDate": "Dec 20, 2026", "imageKey": "turmeric",
        "listed": true,
      ]
      let truck: [String: Any] = [
        "id": "t", "name": "Test Lorry", "plate": "DEMO", "body": "Open body", "capacityKg": 2000,
        "capacityTons": 2, "price": 1200, "etaMin": 25,
      ]
      let order: [String: Any] = [
        "id": "o", "product": "Oranges", "code": "TEST-01", "status": "AWAITING_TRUCK",
        "totalPayable": 510, "quantityKg": 10, "value": 500, "platformFee": 10, "transport": "BOOK",
        "paidAt": "2026-12-15", "destination": "Salem",
      ]
      let job: [String: Any] = [
        "id": "j", "code": "TRIP-01", "pickup": "Erode", "destination": "Salem",
        "status": path == "driver/jobs" ? "PAID" : "ACCEPTED", "total": 1250,
      ]
      let response: Any
      switch (method, path) {
      case ("GET", "me"):
        response =
          ["name": "Sample", "phone": "0000000000", "following": ["c"], "saved": ["c"]]
          as [String: Any]
      case ("GET", "crops"), ("GET", "crops/suggested"):
        response = ["crops": [crop], "hasMore": false] as [String: Any]
      case ("GET", "crops/c"), ("POST", "farmer/crops"), ("PATCH", "farmer/crops/c"):
        response = crop
      case ("GET", "crops/categories"): response = ["Spices"]
      case ("GET", "crops/districts"): response = ["Erode"]
      case ("GET", "farmer/crops"): response = [crop]
      case ("GET", "requests"), ("GET", "farmer/requests"):
        response = [
          ["id": "r", "code": "REQ-01", "quantityKg": 10, "status": "PENDING", "crop": crop]
            as [String: Any]
        ]
      case ("GET", "orders"), ("GET", "farmer/orders"): response = [order]
      case ("GET", "orders/o"): response = order
      case ("GET", "trucks"): response = [truck]
      case ("GET", "bookings/quote/fare"):
        response = ["baseFare": 1200, "loadingFee": 40, "protectionFee": 10, "total": 1250]
      case ("POST", "bookings"):
        guard body?["orderId"] as? String == "o", body?["truckId"] as? String == "t" else {
          throw Failure("Invalid booking")
        }
        response = ["id": "j"]
      case ("GET", "bookings/j"): response = job
      case ("GET", "driver/jobs"), ("GET", "driver/trips"): response = [job]
      case ("GET", "driver/summary"):
        response = ["driver": ["online": true], "truck": truck, "earnings": 1600] as [String: Any]
      case ("GET", "farmer/summary"):
        response = ["farm": farm, "salesValue": 3000] as [String: Any]
      case ("GET", "farmer/demand"): response = ["buyers": [], "trends": []] as [String: [String]]
      case ("GET", "payouts"):
        response =
          [
            "owed": 500, "received": 200, "advancePercent": 30, "holdHours": 24,
            "policy": "SPLIT_ON_LOAD", "payouts": [],
          ] as [String: Any]
      case ("GET", "verification"): response = ["status": "UNVERIFIED"]
      case ("GET", "notifications"), ("GET", "announcements"):
        response = [
          ["id": "n", "title": "Sample notice", "body": "Local only", "read": false]
            as [String: Any]
        ]
      case ("GET", "conversations"):
        response = [["id": "a", "with": ["name": "Sample Farm"]] as [String: Any]]
      case ("GET", "conversations/a/messages"): response = [["id": "m", "body": "Sample message"]]
      case ("GET", "tickets"):
        response = [["id": "ticket", "code": "T-1", "subject": "Sample issue"]]
      case ("GET", "app/config"):
        response = [
          "support": ["email": "help@example.invalid", "phone": "00000000"],
          "update": ["action": "ok"],
        ]
      case ("GET", "payments/config"):
        response = ["enabled": true, "plus": ["months": 3, "amountPaise": 9900]] as [String: Any]
      case ("POST", "payments/start"):
        guard body?["purpose"] as? String == "PLUS_SUBSCRIPTION" else {
          throw Failure("Invalid test payment")
        }
        response =
          [
            "paymentId": "p", "orderId": "o", "keyId": "test", "amountPaise": 9900,
            "currency": "INR", "mode": "TEST",
          ] as [String: Any]
      case ("POST", "farmer/requests/r/accept"):
        guard body?["finalPricePerKg"] as? Int == 55 else { throw Failure("Missing price") }
        response = ["status": "FARMER_ACCEPTED"]
      case ("POST", "requests"):
        guard body?["cropId"] as? String == "c", (body?["quantityKg"] as? Int ?? 0) >= 10 else {
          throw Failure("Invalid request")
        }
        response = ["id": "r"]
      case ("POST", "driver/trips/j/advance"):
        guard body?["to"] as? String == "ACCEPTED" else { throw Failure("Unexpected trip state") }
        response = ["status": "ACCEPTED"]
      case ("POST", "assistant/ask"): response = ["text": "Local response"]
      case ("POST", "conversations/a/read"), ("PUT", "me/saved/c"), ("DELETE", "me/saved/c"):
        response = ["ok": true]
      default: throw Failure("Missing local response for " + method + " " + path)
      }
      return try JSONSerialization.data(withJSONObject: response)
    }
  }
#endif
