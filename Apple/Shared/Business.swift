import PhotosUI
import SwiftUI

struct Camera: UIViewControllerRepresentable {
  @Binding var image: UIImage?
  class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    let owner: Camera
    init(_ owner: Camera) { self.owner = owner }
    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      owner.image = info[.originalImage] as? UIImage
      picker.dismiss(animated: true)
    }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
      picker.dismiss(animated: true)
    }
  }
  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeUIViewController(context: Context) -> UIImagePickerController {
    let controller = UIImagePickerController()
    controller.sourceType = .camera
    controller.delegate = context.coordinator
    return controller
  }
  func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
}
struct Attachment: View {
  let label: String
  @Binding var data: Data?
  @State private var pick: PhotosPickerItem?
  @State private var camera = false
  @State private var image: UIImage?
  @State private var error = ""
  var body: some View {
    Section {
      Text(LocalizedStringKey(label)).font(.headline)
      if let data, let preview = UIImage(data: data) {
        Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 140)
        Button("Clear selection") {
          self.data = nil
          pick = nil
        }
      }
      PhotosPicker("Photo library", selection: $pick, matching: .images)
      if UIImagePickerController.isSourceTypeAvailable(.camera) {
        Button("Take photo") { camera = true }
      }
      if !error.isEmpty { Text(LocalizedStringKey(error)) }
    }.fullScreenCover(isPresented: $camera) { Camera(image: $image).ignoresSafeArea() }
      .task(id: pick) {
        guard let pick else { return }
        do {
          guard let raw = try await pick.loadTransferable(type: Data.self),
            let ui = UIImage(data: raw)
          else { throw Failure("Could not read photo") }
          image = ui
        } catch { self.error = error.localizedDescription }
      }.onChange(of: image) {
        guard let image else { return }
        let size = image.size
        let scale = min(1, 1600 / max(size.width, size.height))
        let rect = CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
          image.draw(in: rect)
        }
        data = resized.jpegData(compressionQuality: 0.72)
        error = ""
        self.image = nil
      }
  }
}
extension API {
  func photo(_ path: String, _ data: Data) async throws {
    _ = try await send(
      path, ["mimeType": "image/jpeg", "data": data.base64EncodedString()], method: "PUT")
  }
}
struct Verification: View {
  @Environment(\.locale) private var locale
  struct StateInfo: Decodable {
    let status: String
    let rejectionReason: String?
  }
  let api: API
  let role: String
  @State private var fields = [String: String]()
  @State private var photos = [String: Data]()
  @State private var gst = true
  @State private var version = 0
  var types: [String] {
    switch role {
    case "DRIVER": return ["DRIVING_LICENCE", "VEHICLE_RC", "VEHICLE_INSURANCE", "VEHICLE_PERMIT"]
    case "FARMER": return ["FARMER_CARD", "LAND_RECORD"]
    default: return [gst ? "GST_CERTIFICATE" : "MSME_CERTIFICATE"]
    }
  }
  var body: some View {
    SheetContent {
      Remote(api: api, path: "verification") { (info: StateInfo) in
        Overview(
          label: "Verification", value: locale.statusName(info.status), icon: "checkmark.shield")
        if let reason = info.rejectionReason { Text(reason) }
        if ["UNVERIFIED", "REJECTED"].contains(info.status) {
          Section("Identification") {
            if role == "FARMER" {
              TextField("Farmer card number", text: $fields.field("farmerCard"))
            } else if role == "DRIVER" {
              TextField("Driving licence", text: $fields.field("licence"))
              TextField("Registration number", text: $fields.field("rcNumber"))
              TextField("Insurance expiry YYYY-MM-DD", text: $fields.field("insuranceExpiry"))
              TextField("Permit expiry YYYY-MM-DD", text: $fields.field("permitExpiry"))
            } else {
              Picker("Certificate", selection: $gst) {
                Text("GST").tag(true)
                Text("Udyam").tag(false)
              }
              TextField(
                LocalizedStringKey(gst ? "GSTIN" : "Udyam"),
                text: $fields.field(gst ? "gstin" : "udyam"))
              TextField("PAN (optional)", text: $fields.field("pan"))
            }
          }.autocorrectionDisabled().textInputAutocapitalization(.characters)
          ForEach(types, id: \.self) { key in
            Attachment(
              label: key.replacingOccurrences(of: "_", with: " ").capitalized, data: $photos[key])
          }
          Submit(label: "Submit for verification", confirm: true) {
            var body: [String: Any] = fields.filter { !$0.value.isEmpty }
            body.removeValue(forKey: gst ? "udyam" : "gstin")
            body["documents"] = types.compactMap { key in
              photos[key].map {
                [
                  "type": key, "filename": key + ".jpg", "mimeType": "image/jpeg",
                  "data": $0.base64EncodedString(),
                ]
              }
            }
            _ = try await api.send("verification", body)
            fields = [:]
            photos = [:]
            version += 1
          }.disabled(!types.allSatisfy { photos[$0] != nil })
        }
      }.id(version)
    }.navigationTitle("Verification")
  }
}
struct Business: View {
  struct Summary: Decodable {
    struct Farm: Decodable {
      let name, district, location: String
      let hasAvatar: Bool?
    }
    struct Truck: Decodable {
      let name, body, plate: String
      let capacityTons: Double
      let price: Int
      let ratePerKm: Int?
    }
    let farm: Farm?
    let truck: Truck?
    let activeTrips, completedTrips, earnings, listedCrops, pendingRequests, awaitingBuyer,
      orderCount, salesValue: Int?
  }
  let api: API
  let role: String
  @State private var values = [String: String]()
  @State private var photo: Data?
  @State private var version = 0
  var body: some View {
    SheetContent {
      Remote(api: api, path: role.lowercased() + "/summary") { (summary: Summary) in
        if let farm = summary.farm {
          Overview(label: "Sales", value: "₹\(summary.salesValue ?? 0)", icon: "chart.bar.fill")
          Section("Farm dashboard") {
            LabeledContent("Listed crops", value: String(summary.listedCrops ?? 0))
            LabeledContent("Pending requests", value: String(summary.pendingRequests ?? 0))
            LabeledContent("Awaiting buyer", value: String(summary.awaitingBuyer ?? 0))
            LabeledContent("Orders", value: String(summary.orderCount ?? 0))

          }
          Section("Farm profile") {
            TextField("Farm name", text: $values.field("name", fallback: farm.name))
            TextField("District", text: $values.field("district", fallback: farm.district))
            TextField("Village or town", text: $values.field("location", fallback: farm.location))
            Submit(label: "Save changes") {
              _ = try await api.send("farmer/farm", values, method: "PATCH")
              version += 1
            }
          }
          Attachment(label: "Farm photo", data: $photo)
          if let photo {
            Submit(label: "Upload photo") {
              try await api.photo("farmer/farm/avatar", photo)
              self.photo = nil
              version += 1
            }
          }
          if farm.hasAvatar == true {
            Submit(label: "Remove photo", confirm: true) {
              _ = try await api.send("farmer/farm/avatar", method: "DELETE")
              version += 1
            }
          }
        } else {
          Overview(label: "Earnings", value: "₹\(summary.earnings ?? 0)", icon: "indianrupeesign")
          Section("Trips") {
            LabeledContent("Active", value: String(summary.activeTrips ?? 0))
            LabeledContent("Completed", value: String(summary.completedTrips ?? 0))

          }
          if let truck = summary.truck {
            Section("Truck") {
              TextField("Vehicle model", text: $values.field("name", fallback: truck.name))
              TextField("Plate", text: $values.field("plate", fallback: truck.plate))
              Picker("Body", selection: $values.field("body", fallback: truck.body)) {
                Text("Open body").tag("Open body")
                Text("Closed body").tag("Closed body")
              }
              LabeledContent("Tonnes") {
                TextField(
                  "Tonnes",
                  text: $values.field("capacityTons", fallback: String(truck.capacityTons))
                ).keyboardType(.decimalPad)
              }
              LabeledContent("Base fare ₹") {
                TextField("Base fare", text: $values.field("price", fallback: String(truck.price)))
                  .keyboardType(.numberPad)
              }
              LabeledContent("₹ per km") {
                TextField(
                  "Rate", text: $values.field("ratePerKm", fallback: String(truck.ratePerKm ?? 0))
                ).keyboardType(.numberPad)
              }
              Submit(label: "Save changes") {
                _ = try await api.send("driver/truck", values, method: "PATCH")
                version += 1
              }
            }
          }
        }
      }.id(version)
    }.navigationTitle(LocalizedStringKey(role == "FARMER" ? "Farm" : "My truck"))
  }
}
struct Demand: View {
  struct Board: Decodable {
    struct Trend: Decodable {
      let category: String
      let requests, totalKg: Int
      let avgPricePerKg: Double?
      let gap: Bool
    }
    struct Buyer: Decodable, Identifiable {
      let id, name: String
      let district, business, market: String?
      let verified: Bool
      let orders: Int
    }
    let trends: [Trend]
    let buyers: [Buyer]
  }
  let api: API
  @State private var radius = 200
  var body: some View {
    SheetContent {
      Stepper("Radius \(radius) km", value: $radius, in: 25...800, step: 25)
      Remote(api: api, path: "farmer/demand?radiusKm=\(radius)") { (board: Board) in
        Section("Demand") {
          ForEach(board.trends, id: \.category) { trend in
            VStack(alignment: .leading) {
              Text(trend.category).bold()
              Text("\(trend.requests) requests · \(trend.totalKg) kg")
              if let price = trend.avgPricePerKg { Text("₹\(price,specifier:"%.2f")/kg") }
              if trend.gap { Text("Supply gap").foregroundStyle(.orange) }
            }
          }
        }
        Section("Buyers") {
          ForEach(board.buyers) { buyer in
            NavigationLink(buyer.business ?? buyer.name) {
              SheetContent {
                Text(buyer.name)
                Text(buyer.district ?? "")
                Text(buyer.market ?? "")
                Text("\(buyer.orders) orders")
                if buyer.verified { Label("Verified", systemImage: "checkmark.seal") }
                Contact(api: api, target: ["buyerId": buyer.id], name: buyer.name)
                Reputation(api: api, subject: "BUYER", id: buyer.id)
              }
            }
          }
        }
      }
    }.navigationTitle("Local demand")
  }
}
struct Payouts: View {
  @Environment(\.locale) private var locale
  struct Ledger: Decodable {
    struct Account: Decodable { let ready: Bool }
    struct Row: Decodable, Identifiable {
      struct Order: Decodable { let product, code: String }
      let id, stageLabel, state: String
      let amount: Int
      let order: Order?
      let releaseAfter, note, failureReason: String?
    }
    let owed, received, advancePercent, holdHours: Int
    let policy: String
    let payouts: [Row]
    let account: Account?
  }
  let api: API
  @State private var fields = [String: String]()
  @State private var version = 0
  @State private var repeatNumber = ""
  var body: some View {
    SheetContent {
      Remote(api: api, path: "payouts") { (ledger: Ledger) in
        Overview(label: "Owed", value: "₹\(ledger.owed)", icon: "banknote")
        LabeledContent("Received", value: "₹\(ledger.received)")
        if ledger.policy == "SPLIT_ON_LOAD" {
          Text("\(ledger.advancePercent)% on loading")
        } else {
          Text("After delivery")
        }
        Text("Hold period \(ledger.holdHours) hours")
        if ledger.account?.ready == true {
          Label("Bank account linked", systemImage: "checkmark.seal")
        } else {
          Section("Bank account") {
            TextField("Beneficiary", text: $fields.field("beneficiaryName"))
            SecureField("Account number", text: $fields.field("accountNumber")).keyboardType(
              .numberPad)
            TextField("Repeat account number", text: $repeatNumber).keyboardType(.numberPad)
            TextField("IFSC", text: $fields.field("ifsc")).textInputAutocapitalization(.characters)
              .autocorrectionDisabled()
            Submit(label: "Link account", confirm: true) {
              _ = try await api.send("payouts/account", fields)
              fields = [:]
              repeatNumber = ""
              version += 1
            }
            .disabled(repeatNumber.isEmpty || fields["accountNumber"] != repeatNumber)
          }
        }
        ForEach(ledger.payouts) { p in
          Section(p.order?.code ?? locale.appText(p.stageLabel)) {
            Text(p.order?.product ?? "")
            Text("\(locale.appText(p.stageLabel)) · ₹\(p.amount)")
            Text(locale.statusName(p.state))
            if let detail = p.failureReason ?? p.note ?? p.releaseAfter { Text(detail) }
          }
        }
      }.id(version)
    }.navigationTitle("Payouts")
  }
}
