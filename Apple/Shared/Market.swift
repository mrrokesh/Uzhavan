import SwiftUI

struct Item: Decodable, Identifiable {
  struct Farm: Decodable {
    let id, name, district: String
    let ownerName, location: String?
    let hasAvatar: Bool?
  }
  struct Crop: Decodable {
    let title: String
    let pricePerKg: Int?
  }
  let id, status: String
  let title, product, code, pickup, destination, grade, harvestDate, about, imageKey: String?
  let quantityKg, expectedKg, reservedKg, minOrderKg, pricePerKg, finalPricePerKg, totalPayable,
    value, total: Int?
  struct Buyer: Decodable {
    let id, name: String
    let business, district, phone: String?
  }
  struct Load: Decodable {
    let product: String
    let quantityKg: Int
  }
  let order: Load?
  let platformFee, goodsValue: Int?
  let proofReceivedBy: String?
  let buyer: Buyer?
  let category, reason, declineReason, headline, photoUpdatedAt: String?
  let sellerVerified: Bool?
  let distanceKm: Double?
  let galleryKeys: [String]?
  let farm: Farm?
  let crop: Crop?
  let hasCustomPhoto, listed: Bool?
  var name: String { title ?? product ?? crop?.title ?? pickup ?? code ?? status }
  var available: Int { (expectedKg ?? 0) - (reservedKg ?? 0) }
  var photo: some View {
    AsyncImage(
      url: hasCustomPhoto == true
        ? URL(string: API.base + "crops/" + id + "/photo?v=" + (photoUpdatedAt ?? "")) : nil
    ) { phase in
      (phase.image ?? Stock.image(imageKey)).resizable().scaledToFill()
    }
  }
  var summary: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(LocalizedStringKey(name)).font(.headline)
      if let farm { Text(farm.name + " · " + farm.district).foregroundStyle(.secondary) }
      if let distanceKm { Text("\(distanceKm,specifier:"%.1f") km away") }
      if let destination { Text("To \(destination)") }
      if let kg = quantityKg { Text("\(kg) kg") }
      if let price = finalPricePerKg ?? pricePerKg ?? crop?.pricePerKg {
        Text("₹\(price)/kg").bold()
      }
      Text(
        LocalizedStringKey(
          listed == false ? "Hidden" : status.replacingOccurrences(of: "_", with: " ").capitalized)
      )
      .font(.caption.bold()).foregroundStyle(.tint)
    }
  }
}

struct Feed: View {
  struct Page: Decodable {
    let crops: [Item]
    let hasMore: Bool
  }
  let api: API
  let path, name: String
  @State private var items = [Item]()
  @State private var search = ""
  @State private var error = ""
  @State private var loading = true
  @State private var more = false
  @State private var filters = [String: String]()
  @State private var filtering = false
  var query: String {
    let local = filters["state", default: "Tamil Nadu"] == "Tamil Nadu"
    return filters.keys.filter {
      $0 != "state" && (local || !["district", "radiusKm"].contains($0))
    }.sorted().map {
      "&" + $0 + "="
        + (filters[$0]?.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
    }.joined()
  }
  @State private var adding = false
  var isDriver: Bool { path.hasPrefix("driver/") }
  var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Label(title, systemImage: roles.count == 1 ? "basket.fill" : "leaf.fill").font(.headline)
          .foregroundStyle(Palette.accent)
        Spacer()
        NavigationLink {
          Inbox(api: api, path: "notifications")
        } label: {
          Image(systemName: "bell").frame(width: 42, height: 42).background(.white, in: Circle())
        }.accessibilityLabel("Notifications")
      }
      Text(LocalizedStringKey(name)).font(.system(.largeTitle, design: .serif, weight: .bold))
    }.padding(.horizontal, 22).padding(.top, 10)
  }
  var shortcuts: some View {
    HStack(spacing: 10) {
      if path == "crops" {
        NavigationLink {
          CollectionScreen(api: api, kind: "Suggested")
        } label: {
          Label("Suggested", systemImage: "sparkles")
        }
        Spacer()
        Button {
          filtering = true
        } label: {
          Label("Filters", systemImage: "slider.horizontal.3")
        }
      } else if path == "farmer/crops" {
        NavigationLink {
          Demand(api: api)
        } label: {
          Label("Local demand", systemImage: "chart.line.uptrend.xyaxis")
        }
        Spacer()
        Button {
          adding = true
        } label: {
          Label("Add crop", systemImage: "plus.circle.fill")
        }
      } else if isDriver {
        NavigationLink {
          Business(api: api, role: "DRIVER")
        } label: {
          Label("Truck and earnings", systemImage: "truck.box")
        }
        Spacer()
        NavigationLink {
          Verification(api: api, role: "DRIVER")
        } label: {
          Image(systemName: "checkmark.shield")
        }.accessibilityLabel("Verification")
      } else {
        NavigationLink {
          Inbox(api: api, path: "conversations")
        } label: {
          Label("Messages", systemImage: "bubble.left.and.bubble.right")
        }
        Spacer()
        NavigationLink {
          Support(api: api)
        } label: {
          Label("Help and support", systemImage: "questionmark.circle")
        }
      }
    }.font(.subheadline.bold()).padding(.horizontal, 18).frame(minHeight: 54)
      .background(.white, in: RoundedRectangle(cornerRadius: 18))
  }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 0) {
          VStack(spacing: 0) {
            header
            Fields(driver: isDriver).frame(height: 116)
          }.background(Palette.sky)
          LazyVStack(spacing: 16) {
            shortcuts
            if path == "crops" {
              HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Palette.accent)
                TextField(
                  "Search crops", text: $search,
                  prompt: Text("Search crops").foregroundColor(Palette.ink.opacity(0.65))
                ).autocorrectionDisabled()
                if !search.isEmpty {
                  Button {
                    search = ""
                  } label: {
                    Image(systemName: "xmark.circle.fill")
                  }.accessibilityLabel("Clear")
                }
              }.padding(.horizontal, 16).frame(minHeight: 50).background(.white, in: Capsule())
            }
            if !error.isEmpty {
              Text(LocalizedStringKey(error)).foregroundStyle(.red)
              Button("Retry") { Task { await load() } }
            }
            ForEach(items) { item in
              NavigationLink {
                Detail(api: api, path: path, item: item)
              } label: {
                RecordCard(item: item)
              }
              .buttonStyle(.plain).accessibilityIdentifier("record-" + item.id)
            }
            if loading {
              ProgressView().padding()
            } else if more {
              Button("Load more") { Task { await load(append: true) } }.buttonStyle(.bordered)
            } else if items.isEmpty && error.isEmpty {
              VStack(spacing: 14) {
                Image(systemName: isDriver ? "truck.box" : "basket").font(.largeTitle)
                  .foregroundStyle(Palette.accent)
                Text("No results. Pull down to refresh.").multilineTextAlignment(.center)
              }.padding(32)
            }
          }.padding(.horizontal, 18).padding(.bottom, 36).padding(.top, -22)
        }
      }.scrollDismissesKeyboard(.interactively)
        .background(
          VStack(spacing: 0) {
            Palette.sky.frame(height: 165)
            Palette.paper
          }.ignoresSafeArea()
        )
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding, onDismiss: { Task { await load() } }) { Listing(api: api) }
        .refreshable { await load() }
        .sheet(isPresented: $filtering) { Filters(api: api, values: $filters) }
        .onAppear {
          if path == "crops", api.token != "fixture", filters.isEmpty,
            let place = UserDefaults.standard.dictionary(forKey: "marketLocation")
              as? [String: String]
          {
            filters = place
          }
        }
        .task(id: search + query) {
          if !search.isEmpty { try? await Task.sleep(for: .milliseconds(350)) }
          if !Task.isCancelled { await load() }
          if path != "crops" && path != "farmer/crops" {
            while !Task.isCancelled {
              try? await Task.sleep(for: .seconds(15))
              if !Task.isCancelled { await load(quiet: true) }
            }
          }
        }

    }
  }
  func load(append: Bool = false, quiet: Bool = false) async {
    if !quiet { loading = true }
    error = ""
    defer { if !Task.isCancelled { loading = false } }
    do {
      if path == "crops" {
        let q = search.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        let page: Page = try await api.get(
          "crops?offset=\(append ? items.count : 0)&q=" + q + query)
        try Task.checkCancellation()
        items = append ? items + page.crops : page.crops
        more = page.hasMore
      } else {
        items = try await api.get(path)
      }
    } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
  }
}
struct Detail: View {
  @Environment(\.locale) private var locale
  struct Action: Identifiable {
    let id, route: String
    let body: [String: Any]
  }
  let api: API
  let path: String
  let item: Item
  @Environment(\.dismiss) var dismiss
  @State private var input = ""
  @State private var reason = ""
  @State private var pending: Action?
  @State private var busy = false
  @State private var error = ""
  func action(_ label: String, _ route: String, _ body: [String: Any] = [:]) -> some View {
    Button {
      pending = Action(id: label, route: route, body: body)
    } label: {
      Text(LocalizedStringKey(label)).bold().frame(maxWidth: .infinity, minHeight: 44)
        .foregroundStyle(.white)
        .background(
          route.hasSuffix("cancel") || route.hasSuffix("decline") ? Palette.rust : Palette.accent,
          in: Capsule())
    }
  }
  var body: some View {
    SheetContent {
      Section { RecordCard(item: item, detail: true) }.listRowBackground(Color.clear).listRowInsets(
        EdgeInsets())

      if path.hasPrefix("driver/"), let order = item.order {
        Text("\(order.product) · \(order.quantityKg) kg")
      }
      if let name = item.proofReceivedBy { Text("Received by \(name)") }
      if let goods = item.goodsValue, let fee = item.platformFee {
        LabeledContent("Goods", value: "₹\(goods)")
        LabeledContent("Platform fee", value: "₹\(fee)")
      }
      if let pickup = item.pickup { LabeledContent("Pickup", value: pickup) }
      if let grade = item.grade { Text(LocalizedStringKey(grade)) }
      if let date = item.harvestDate { LabeledContent("Harvest", value: date) }
      if let about = item.about { Text(about) }
      if let price = path.hasPrefix("farmer") ? item.value : (item.totalPayable ?? item.total) {
        LabeledContent("Total", value: "₹\(price)")
      }

      Section {
        if path == "orders" { OrderTools(api: api, id: item.id) }
        if path.hasSuffix("orders") && item.status == "DELIVERED" {
          NavigationLink("Order reviews") { Reviews(api: api, order: item.id) }
        }
        if path == "farmer/crops" {
          NavigationLink("Edit listing") { Listing(api: api, original: item) }
          Submit(label: "Delete listing", confirm: true) {
            _ = try await api.send(path + "/" + item.id, method: "DELETE")
            dismiss()
          }
        }
        if let buyer = item.buyer {
          Text(buyer.business ?? buyer.name)
          Text(buyer.district ?? "")
          Contact(api: api, target: ["buyerId": buyer.id], name: buyer.name)
          Reputation(api: api, subject: "BUYER", id: buyer.id)
        }
        if let reason = item.declineReason { Text(reason) }
        if path == "crops" {
          CropTools(api: api, item: item)
          SafetyMenu(api: api, subject: ["cropId": item.id], wide: true)
        }
        controls
        if busy { ProgressView() }
        if !error.isEmpty { Text(LocalizedStringKey(error)).foregroundStyle(.red) }
      }
    }
    .navigationTitle(LocalizedStringKey(item.name)).navigationBarTitleDisplayMode(.inline)
    .disabled(busy)
    .alert(
      item.name, isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
      presenting: pending
    ) { choice in
      Button(LocalizedStringKey(choice.id)) { perform(choice) }
      Button("Cancel", role: .cancel) {}
    } message: { _ in
      Text(
        LocalizedStringKey(
          api.token == "fixture" ? "Local test only" : "Confirm this action on your live account."))
    }
  }
  @ViewBuilder var controls: some View {
    let route = path + "/" + item.id + "/"
    if path == "crops" {
      let kg = Int(input) ?? 0
      let min = item.minOrderKg ?? 1
      TextField("Quantity in kg (min \(min))", text: $input).keyboardType(.numberPad)
      if kg >= min && kg <= item.available, let price = item.pricePerKg {
        Text("Estimated crop value ₹\(Double(kg)*Double(price),specifier:"%.2f")")
        Text("The farmer confirms the final price.").font(.caption)
      }
      action(
        locale.appText("Request %lld kg", kg), "requests", ["cropId": item.id, "quantityKg": kg]
      )
      .disabled(kg < min || kg > item.available)
    } else if path == "farmer/requests" && item.status == "PENDING" {
      TextField("Final ₹/kg", text: $input).keyboardType(.numberPad)
      let price = Int(input) ?? 0
      action(
        locale.appText("Accept at ₹%lld/kg", price), route + "accept", ["finalPricePerKg": price]
      ).disabled(
        price <= 0)
      TextField("Reason for declining (optional)", text: $reason)
      action("Decline request", route + "decline", ["reason": reason])
    } else if path == "requests" {
      if item.status == "PENDING" {
        TextField("New quantity in kg", text: $input).keyboardType(.numberPad)
        Submit(label: "Update quantity", confirm: true) {
          _ = try await api.send(
            path + "/" + item.id, ["quantityKg": Int(input) ?? 0], method: "PATCH")
          dismiss()
        }.disabled((Int(input) ?? 0) < 1)
        action("Cancel request", route + "cancel")
      }
      if item.status == "FARMER_ACCEPTED" {
        if let total = item.totalPayable {
          action(locale.appText("Confirm order for ₹%lld", total), route + "confirm")
        }
        action("Decline offer", route + "decline")
      }
    } else if path.hasPrefix("driver/") {
      if let pickup = item.pickup { Directions(place: pickup) }
      if let dest = item.destination { Directions(place: dest) }
      if item.status == "PAID" { action("Decline job", "driver/trips/" + item.id + "/decline") }
      if ["ACCEPTED", "ARRIVED_PICKUP"].contains(item.status) {
        TextField("Cancellation reason", text: $input)
        action("Cancel trip", route + "cancel", ["reason": input]).disabled(input.count < 3)
      }
      let steps = [
        "PAID": ("Accept job", "ACCEPTED"), "ACCEPTED": ("Arrived at pickup", "ARRIVED_PICKUP"),
        "ARRIVED_PICKUP": ("Confirm loaded", "LOADED"), "LOADED": ("Start delivery", "IN_TRANSIT"),
        "IN_TRANSIT": ("Confirm delivery", "DELIVERED"),
      ]
      if let step = steps[item.status] {
        let delivery = step.1 == "DELIVERED"
        if delivery { TextField("Received by", text: $input) }
        action(
          step.0, "driver/trips/" + item.id + "/advance",
          delivery ? ["to": step.1, "receivedBy": input] : ["to": step.1]
        )
        .disabled(delivery && input.count < 2)
      }
    }
  }
  func perform(_ choice: Action) {
    busy = true
    Task {
      defer { busy = false }
      do {
        _ = try await api.send(choice.route, choice.body)
        dismiss()
      } catch { self.error = error.localizedDescription }
    }
  }
}

struct Listing: View {
  struct Saved: Decodable { let id: String }

  @State private var photo: Data?
  @State private var removePhoto = false
  @State private var savedID: String?
  @State private var listed = true
  @State private var variety = ""
  @State private var area = ""
  @State private var method = ""
  @State private var stock = "farm"
  @State private var accurate = false
  @State private var loaded = false
  let api: API
  @Environment(\.dismiss) var dismiss
  var original: Item? = nil
  @State private var fields = ["grade": "Grade A", "status": "ready"]
  @State private var date = Date()
  @State private var busy = false
  @State private var message = ""
  var body: some View {
    NavigationStack {
      SheetContent {
        TextField("Crop name", text: $fields.field("title", fallback: ""))
        TextField("Category", text: $fields.field("category", fallback: ""))
        TextField("Grade", text: $fields.field("grade", fallback: ""))
        TextField("Description", text: $fields.field("about", fallback: ""), axis: .vertical)
        DisclosureGroup("Variety and farming method") {
          TextField("Variety", text: $variety)
          TextField("Farming method", text: $method)
          TextField("Farm area in acres", text: $area).keyboardType(.decimalPad)
          Picker("Stock photo", selection: $stock) {
            ForEach(["farm", "orange", "turmeric", "pomegranate", "orchard", "grove"], id: \.self) {
              Text(LocalizedStringKey($0.capitalized)).tag($0)
            }
          }
        }
        if original == nil { NavigationLink("Farm address") { Business(api: api, role: "FARMER") } }
        Picker("Status", selection: $fields.field("status", fallback: "ready")) {
          Text("Ready").tag("ready")
          Text("Upcoming").tag("upcoming")
        }
        if fields["harvestDate"] != nil {
          TextField("Harvest", text: $fields.field("harvestDate"))
        } else {
          DatePicker("Harvest", selection: $date, displayedComponents: .date)
        }
        Toggle("Visible to buyers", isOn: $listed)
        Attachment(label: "Crop photo", data: $photo)
        if original?.hasCustomPhoto == true && photo == nil {
          Toggle("Remove photo", isOn: $removePhoto)
        }
        Section("Quantity and price") {
          TextField("Expected kg", text: $fields.field("expectedKg", fallback: ""))
          TextField("Minimum order in kg", text: $fields.field("minOrderKg", fallback: ""))
          TextField("₹ per kg", text: $fields.field("pricePerKg", fallback: ""))
        }.keyboardType(.numberPad)
        if listed && original == nil { Toggle("I confirm the crop details", isOn: $accurate) }
        if busy { ProgressView() }
        if !message.isEmpty { Text(LocalizedStringKey(message)).foregroundStyle(.red) }
        Button(
          LocalizedStringKey(
            savedID != nil
              ? "Retry photo"
              : original == nil ? (listed ? "Publish listing" : "Save draft") : "Save changes")
        ) {
          busy = true
          Task {
            defer { busy = false }
            do {
              if savedID == nil {
                var body: [String: Any] = fields
                body["listed"] = listed
                if fields["status"] != original?.status {
                  body["statusLabel"] =
                    fields["status"] == "ready" ? "Ready now" : "Upcoming harvest"
                }
                guard !listed || original != nil || accurate else {
                  throw Failure("Confirm the crop details before publishing.")
                }
                let name = fields["title"] ?? ""
                if !variety.isEmpty && !name.localizedCaseInsensitiveContains(variety) {
                  body["title"] = variety + " " + name
                }
                var about = fields["about"] ?? ""
                if !method.isEmpty { about += " Farming method: " + method + "." }
                if !area.isEmpty { about += " Farm area: " + area + " acres." }
                body["about"] = about
                if original?.imageKey != stock {
                  body["imageKey"] = stock
                  body["galleryKeys"] = [stock]
                }
                if original == nil {
                  body["harvestDate"] = date.formatted(date: .abbreviated, time: .omitted)
                }
                let path = original.map { "farmer/crops/" + $0.id } ?? "farmer/crops"
                let data = try await api.send(
                  path, body, method: original == nil ? "POST" : "PATCH")
                savedID = try JSONDecoder().decode(Saved.self, from: data).id
              }
              if let savedID {
                let path = "farmer/crops/" + savedID + "/photo"
                if let photo {
                  try await api.photo(path, photo)
                } else if removePhoto {
                  _ = try await api.send(path, method: "DELETE")
                }
              }
              dismiss()
            } catch { message = error.localizedDescription }
          }
        }
      }.disabled(busy).navigationTitle(
        LocalizedStringKey(original == nil ? "New crop" : "Edit listing")
      )
      .onAppear {
        guard !loaded, let o = original else { return }
        loaded = true
        fields = [
          "title": o.title ?? "", "category": o.category ?? "", "grade": o.grade ?? "",
          "about": o.about ?? "", "status": o.status, "expectedKg": String(o.expectedKg ?? 0),
          "minOrderKg": String(o.minOrderKg ?? 0), "pricePerKg": String(o.pricePerKg ?? 0),
          "harvestDate": o.harvestDate ?? "",
        ]
        stock = o.imageKey ?? "farm"
        listed = o.listed ?? true
      }
      .toolbar { Button("Cancel") { dismiss() }.disabled(busy) }
    }
  }
}

struct Availability: View {
  struct Summary: Decodable {
    struct Driver: Decodable { let online: Bool }
    let driver: Driver
  }
  let api: API
  @State private var online: Bool?
  @State private var busy = false
  @State private var message = ""
  var body: some View {
    Section("Availability") {
      if let online {
        Button(LocalizedStringKey(online ? "Go offline" : "Go online")) {
          busy = true
          Task {
            defer { busy = false }
            do {
              _ = try await api.send("driver/availability", ["online": !online], method: "PATCH")
              self.online = !online
              message = ""
            } catch { message = error.localizedDescription }
          }
        }.disabled(busy)
      }
      if !message.isEmpty { Text(LocalizedStringKey(message)) }
    }.task {
      do {
        let summary: Summary = try await api.get("driver/summary")
        online = summary.driver.online
      } catch { message = error.localizedDescription }
    }
  }
}
