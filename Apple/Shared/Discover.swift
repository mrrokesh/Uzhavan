import SwiftUI

enum Places {
  static let states = [
    "Andhra Pradesh", "Arunachal Pradesh", "Assam", "Bihar", "Chhattisgarh", "Goa", "Gujarat",
    "Haryana", "Himachal Pradesh", "Jharkhand", "Karnataka", "Kerala", "Madhya Pradesh",
    "Maharashtra", "Manipur", "Meghalaya", "Mizoram", "Nagaland", "Odisha", "Punjab", "Rajasthan",
    "Sikkim", "Tamil Nadu", "Telangana", "Tripura", "Uttar Pradesh", "Uttarakhand", "West Bengal",
    "Andaman and Nicobar Islands", "Chandigarh", "Dadra and Nagar Haveli and Daman and Diu",
    "Delhi", "Jammu and Kashmir", "Ladakh", "Lakshadweep", "Puducherry",
  ]
  static let districts = [
    "Ariyalur", "Chengalpattu", "Chennai", "Coimbatore", "Cuddalore", "Dharmapuri", "Dindigul",
    "Erode", "Kallakurichi", "Kancheepuram", "Kanyakumari", "Karur", "Krishnagiri", "Madurai",
    "Mayiladuthurai", "Nagapattinam", "Namakkal", "Nilgiris", "Perambalur", "Pudukkottai",
    "Ramanathapuram", "Ranipet", "Salem", "Sivaganga", "Tenkasi", "Thanjavur", "Theni",
    "Thoothukudi", "Tiruchirappalli", "Tirunelveli", "Tirupathur", "Tiruppur", "Tiruvallur",
    "Tiruvannamalai", "Tiruvarur", "Vellore", "Viluppuram", "Virudhunagar",
  ]
}
struct Filters: View {
  let api: API
  @Binding var values: [String: String]
  @State private var draft = [String: String]()
  @Environment(\.dismiss) var dismiss
  var body: some View {
    NavigationStack {
      SheetContent {
        Picker("Harvest", selection: $draft.field("status")) {
          Text("All").tag("")
          Text("Ready").tag("ready")
          Text("Upcoming").tag("upcoming")
        }
        Picker("Sort by", selection: $draft.field("sort")) {
          Text("Newest").tag("")
          Text("Distance").tag("distance")
          Text("Price ↑").tag("priceLow")
          Text("Price ↓").tag("priceHigh")
        }
        Picker(
          "State",
          selection: Binding(
            get: { draft["state"] ?? "Tamil Nadu" },
            set: {
              draft["state"] = $0
              draft["district"] = nil
            })
        ) {
          ForEach(Places.states, id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
        }
        if draft["state", default: "Tamil Nadu"] == "Tamil Nadu" {
          Picker("District", selection: $draft.field("district")) {
            Text("All").tag("")
            ForEach(Places.districts, id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
          }
        } else {
          TextField("District", text: $draft.field("district"))
          Text("Distance filtering is available in Tamil Nadu. Showing the full market.")
        }
        Remote(api: api, path: "crops/categories") { (categories: [String]) in
          Picker("Category", selection: $draft.field("category")) {
            Text("All").tag("")
            ForEach(categories, id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
          }
        }
        Section("Distance and price") {
          TextField("Radius in km (10–800)", text: $draft.field("radiusKm"))
          TextField("Minimum ₹/kg", text: $draft.field("minPrice"))
          TextField("Maximum ₹/kg", text: $draft.field("maxPrice"))
        }.keyboardType(.numberPad)
        Toggle(
          "Verified sellers only",
          isOn: Binding(
            get: { draft["verifiedOnly"] == "true" },
            set: { draft["verifiedOnly"] = $0 ? "true" : nil }))
        Button("Clear filters") { draft = [:] }
      }.navigationTitle("Filters")
        .toolbar {
          Button("Apply") {
            values = draft.filter { !$0.value.isEmpty }
            if api.token != "fixture" {
              UserDefaults.standard.set(
                values.filter { ["state", "district", "radiusKm"].contains($0.key) },
                forKey: "marketLocation")
            }
            dismiss()
          }
        }
        .onAppear { draft = values }
    }
  }
}
struct LibraryInfo: Decodable { let saved, following: [String] }
struct CollectionScreen: View {
  struct Results: Decodable { let crops: [Item] }
  let api: API
  let kind: String
  var body: some View {
    SheetContent {
      if kind == "saved" || kind == "following" {
        Remote(api: api, path: "me") { (info: LibraryInfo) in
          let ids = kind == "saved" ? info.saved : info.following
          if ids.isEmpty { Text("No crops yet") }
          ForEach(ids, id: \.self) { id in
            Remote(api: api, path: "crops/" + id) { (item: Item) in link(item) }
          }
        }
      } else {
        Remote(
          api: api, path: kind == "Suggested" ? "crops/suggested?limit=12" : "crops?farmId=" + kind
        ) { (results: Results) in
          ForEach(results.crops) { item in link(item) }
        }
      }
    }.navigationTitle(
      LocalizedStringKey(
        kind == "saved"
          ? "Saved crops"
          : kind == "following" ? "Following" : kind == "Suggested" ? kind : "Farm listings"))
  }
  func link(_ item: Item) -> some View {
    NavigationLink {
      Detail(api: api, path: "crops", item: item)
    } label: {
      item.summary
    }
  }
}
struct CropTools: View {
  let api: API
  let item: Item
  @State private var version = 0
  var body: some View {
    if let reason = item.reason { Text(reason) }
    if item.sellerVerified == true { Label("Verified seller", systemImage: "checkmark.seal") }
    if let farm = item.farm {
      NavigationLink("Farm profile") {
        SheetContent {
          if farm.hasAvatar == true {
            AsyncImage(url: URL(string: API.base + "farms/" + farm.id + "/avatar")) {
              $0.image?.resizable().scaledToFit()
            }
          }
          Text(farm.name).font(.title2)
          Text(farm.ownerName ?? "")
          Directions(place: (farm.location ?? "") + " " + farm.district)
          NavigationLink("Farm listings") { CollectionScreen(api: api, kind: farm.id) }
          Reputation(api: api, subject: "FARM", id: farm.id)
          Contact(api: api, target: ["farmId": farm.id], name: farm.name)
        }
      }
      Contact(api: api, target: ["farmId": farm.id, "cropId": item.id], name: farm.name)
    }
    Remote(api: api, path: "me") { (info: LibraryInfo) in
      let saved = info.saved.contains(item.id)
      let following = info.following.contains(item.id)
      Submit(label: saved ? "Remove from saved" : "Save crop") {
        _ = try await api.send("me/saved/" + item.id, method: saved ? "DELETE" : "PUT")
        version += 1
      }
      Submit(label: following ? "Unfollow" : "Follow crop") {
        _ = try await api.send("me/follows/" + item.id, method: following ? "DELETE" : "PUT")
        version += 1
      }
    }.id(version)
  }
}
