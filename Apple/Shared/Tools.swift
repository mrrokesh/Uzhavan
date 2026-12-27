import SwiftUI

struct Remote<T: Decodable, Content: View>: View {
  let api: API
  let path: String
  var poll = false
  @ViewBuilder var content: (T) -> Content
  @State private var value: T?
  @State private var error = ""
  var body: some View {
    Group {
      if let value { content(value) }
      if !error.isEmpty {
        Text(LocalizedStringKey(error)).foregroundStyle(.red)
        Button("Retry") { Task { await load() } }
      } else if value == nil {
        ProgressView()
      }
    }.task(id: path) {
      repeat {
        await load()
        if !poll { break }
        try? await Task.sleep(for: .seconds(10))
      } while !Task.isCancelled
    }.refreshable { await load() }
  }
  func load() async {
    do {
      let result: T = try await api.get(path)
      try Task.checkCancellation()
      value = result
      error = ""
    } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
  }
}
struct Submit: View {
  let label: String
  var confirm = false
  let work: () async throws -> Void
  @State private var busy = false
  @State private var message = ""
  @State private var ask = false
  var body: some View {
    Button {
      if confirm { ask = true } else { run() }
    } label: {
      HStack {
        if busy {
          ProgressView()
        } else {
          Text(LocalizedStringKey(label)).font(.subheadline.bold())
          Spacer()
          Image(systemName: "arrow.right").font(.caption.bold())
        }
      }.padding(.vertical, 10).padding(.horizontal, 14).foregroundStyle(Palette.accent).background(
        Palette.soft, in: RoundedRectangle(cornerRadius: 13))
    }.disabled(busy)
      .confirmationDialog(LocalizedStringKey(label), isPresented: $ask, titleVisibility: .visible) {
        Button(LocalizedStringKey(label)) { run() }
      }
      .alert(
        "Unable to complete",
        isPresented: Binding(get: { !message.isEmpty }, set: { _ in message = "" })
      ) {
        Button("OK") {}
      } message: {
        Text(LocalizedStringKey(message))
      }
  }
  func run() {
    busy = true
    Task {
      defer { busy = false }
      do { try await work() } catch { message = error.localizedDescription }
    }
  }
}
struct AccountTools: View {
  let api: API
  let role: String
  @AppStorage("lock") var lock = false
  var body: some View {
    Section("My details") {
      NavigationLink {
        Profile(api: api, role: role)
      } label: {
        MenuTile(name: "Edit profile")
      }
      NavigationLink {
        Verification(api: api, role: role)
      } label: {
        MenuTile(name: "Verification")
      }
      if role == "FARMER" {
        NavigationLink {
          Business(api: api, role: role)
        } label: {
          MenuTile(name: "Farm dashboard")
        }
        NavigationLink {
          Demand(api: api)
        } label: {
          MenuTile(name: "Local demand")
        }
        NavigationLink {
          Payouts(api: api)
        } label: {
          MenuTile(name: "Payouts")
        }
      } else if role == "DRIVER" {
        NavigationLink {
          Business(api: api, role: role)
        } label: {
          MenuTile(name: "Truck and earnings")
        }
      } else {
        NavigationLink {
          CollectionScreen(api: api, kind: "saved")
        } label: {
          MenuTile(name: "Saved crops")
        }
        NavigationLink {
          CollectionScreen(api: api, kind: "following")
        } label: {
          MenuTile(name: "Following")
        }
      }
    }
    Section("Inbox") {
      if role != "DRIVER" {
        NavigationLink {
          Inbox(api: api, path: "conversations")
        } label: {
          MenuTile(name: "Messages")
        }
      }
      NavigationLink {
        Inbox(api: api, path: "notifications")
      } label: {
        MenuTile(name: "Notifications")
      }
      NavigationLink {
        Inbox(api: api, path: "announcements")
      } label: {
        MenuTile(name: "Announcements")
      }
      NavigationLink {
        Support(api: api)
      } label: {
        MenuTile(name: "Help and support")
      }
      NavigationLink {
        Thread(api: api, path: "assistant/ask", name: "Ask Uzhavan")
      } label: {
        MenuTile(name: "Ask Uzhavan")
      }
    }
    Section("Privacy and safety") {
      if role != "DRIVER" {
        NavigationLink("Blocked people") { BlockedPeople(api: api) }
      }
      NavigationLink("Terms of use") { Terms() }
      Link("Privacy policy", destination: URL(string: API.base.replacingOccurrences(of: "/api/", with: "/privacy"))!)
    }
    Section("Preferences") {
      Toggle("Require Face ID or passcode", isOn: $lock)
      LanguagePicker()
      PushControl(api: api)
    }
  }
}

struct Profile: View {
  struct Info: Decodable {
    let name, phone: String
    let business, district, warehouse, market: String?
  }
  let api: API
  let role: String
  @Environment(\.dismiss) var dismiss
  @State private var values = [String: String]()
  @State private var ready = false
  @State private var error = ""
  var body: some View {
    SheetContent {
      if ready {
        TextField("Full name", text: $values.field("name"))
        TextField("Phone", text: $values.field("phone")).keyboardType(.phonePad)
        if role == "BUYER" {
          TextField("Business", text: $values.field("business"))
          TextField("District", text: $values.field("district"))
          TextField("Market", text: $values.field("market"))
          TextField("Warehouse", text: $values.field("warehouse"))
        }
        Submit(label: "Save changes") {
          _ = try await api.send("me", values.filter { !$0.value.isEmpty }, method: "PATCH")
          dismiss()
        }
      } else if error.isEmpty {
        ProgressView()
      } else {
        Text(LocalizedStringKey(error))
      }
    }.navigationTitle("Edit profile").task {
      do {
        let info: Info = try await api.get("me")
        values = ["name": info.name, "phone": info.phone]
        if role == "BUYER" {
          values["district"] = info.district
          values["business"] = info.business
          values["market"] = info.market
          values["warehouse"] = info.warehouse
        }
        ready = true
      } catch { self.error = error.localizedDescription }
    }
  }
}

struct Inbox: View {
  @Environment(\.locale) private var locale
  struct Entry: Decodable, Identifiable {
    struct Party: Decodable { let name: String }
    let id: String
    let title, body, subject, code, status, lastMessageBody, readAt, createdAt, publishedAt: String?
    let read, unread: Bool?
    let with: Party?
  }
  let api: API
  let path: String
  @State private var version = 0
  @State private var adding = false
  var body: some View {
    SheetContent {
      Remote(api: api, path: path, poll: true) { (rows: [Entry]) in
        if rows.isEmpty { Text("No messages yet") }
        ForEach(rows) { entry in
          if let party = entry.with {
            NavigationLink {
              Thread(api: api, path: path + "/" + entry.id + "/messages", name: party.name)
            } label: {
              HStack(spacing: 12) {
                Text(String(party.name.prefix(1)).uppercased()).bold().frame(width: 44, height: 44)
                  .background(Palette.soft, in: Circle()).foregroundStyle(Palette.accent)
                  .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                  Text(party.name).bold()
                  if let last = entry.lastMessageBody {
                    Text(last).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                  }
                }
              }.padding(.vertical, 5)
                .badge(entry.unread == true ? 1 : 0)
            }
          } else if let code = entry.code {
            NavigationLink {
              Thread(api: api, path: path + "/" + code, name: code)
            } label: {
              VStack(alignment: .leading) {
                Text(entry.subject ?? code)
                Text(code + " · " + locale.statusName(entry.status ?? "")).font(.caption)
              }
            }
          } else {
            VStack(alignment: .leading, spacing: 8) {
              Text(entry.title ?? "").font(.headline)
              Text(entry.body ?? "")
              Text(String((entry.createdAt ?? entry.publishedAt ?? "").prefix(10))).font(.caption)
              if entry.read == false || (path == "notifications" && entry.readAt == nil) {
                Submit(label: "Mark as read") {
                  _ = try await api.send(path + "/" + entry.id + "/read", [:])
                  version += 1
                }
              }
            }
          }
        }
      }.id(version)
    }.navigationTitle(LocalizedStringKey(path == "conversations" ? "Messages" : path.capitalized))
      .toolbar {
        if path == "tickets" {
          Button("New ticket") { adding = true }
        } else if path != "conversations" {
          Submit(label: "Read all") {
            _ = try await api.send(path + "/read-all", [:])
            version += 1
          }
        }
      }.sheet(isPresented: $adding, onDismiss: { version += 1 }) { NewTicket(api: api) }
  }
}
struct Thread: View {
  @Environment(\.locale) private var locale
  struct Line: Decodable, Identifiable {
    struct Author: Decodable { let name: String }
    let id: String
    let body: String?
    let author, sender: Author?
  }
  struct Ticket: Decodable { let messages: [Line] }
  struct Answer: Decodable { let text: String }
  let api: API
  let path, name: String
  @State private var draft = ""
  @State private var lines = [Line]()
  @State private var error = ""
  var assistant: Bool { path == "assistant/ask" }
  var ticket: Bool { path.hasPrefix("tickets/") }
  var body: some View {
    VStack {
      ScrollViewReader { proxy in
        List(lines) { line in
          VStack(alignment: .leading, spacing: 6) {
            Text(
              assistant
                ? locale.appText(line.sender?.name ?? "")
                : line.sender?.name ?? line.author?.name ?? ""
            ).font(.caption.bold())
              .foregroundStyle(.tint)
            Text(line.body ?? "").textSelection(.enabled)
          }.padding(14).background(
            line.sender?.name == "You" ? Palette.soft : Color.white,
            in: RoundedRectangle(cornerRadius: 18)
          ).listRowBackground(Color.clear).listRowSeparator(.hidden).id(line.id)
        }.scrollContentBackground(.hidden).background(Palette.paper).onChange(of: lines.last?.id) {
          if let id = lines.last?.id { proxy.scrollTo(id, anchor: .bottom) }
        }
      }
      if !error.isEmpty { Text(LocalizedStringKey(error)).foregroundStyle(.red) }
      HStack {
        TextField("Write a message", text: $draft, axis: .vertical).lineLimit(1...5).textFieldStyle(
          SoftFieldStyle())
        Submit(label: "Send") {
          let text = draft
          if assistant {
            let data = try await api.send(path, ["question": text])
            let reply = try JSONDecoder().decode(Answer.self, from: data)
            for (user, body) in [("You", text), ("Uzhavan", reply.text)] {
              lines.append(
                Line(id: UUID().uuidString, body: body, author: nil, sender: .init(name: user)))
            }
          } else {
            _ = try await api.send(path + (ticket ? "/reply" : ""), ["body": text])
            await load()
          }
          if draft == text { draft = "" }
        }.fixedSize(horizontal: true, vertical: false).disabled(
          draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }.padding()
    }.navigationTitle(assistant ? locale.appText("Ask Uzhavan") : name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if !assistant && !ticket {
          SafetyMenu(api: api, subject: ["conversationId": String(path.split(separator: "/")[1])])
        }
      }
      .task {
        guard !assistant else { return }
        while !Task.isCancelled {
          await load()
          try? await Task.sleep(for: .seconds(6))
        }
      }
  }
  func load() async {
    do {
      if ticket {
        let t: Ticket = try await api.get(path)
        lines = t.messages
      } else {
        let next: [Line] = try await api.get(path)
        if lines.last?.id != next.last?.id {
          _ = try await api.send(String(path.dropLast(8)) + "read", [:])
        }
        lines = next
      }
      error = ""
    } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
  }
}
struct Contact: View {
  @Environment(\.locale) private var locale
  struct ID: Decodable, Identifiable { let id: String }
  let api: API
  let target: [String: String]
  let name: String
  @State private var chat: ID?
  var body: some View {
    Submit(label: locale.appText("Message %@", name)) {
      chat = try await JSONDecoder().decode(ID.self, from: api.send("conversations", target))
    }.sheet(item: $chat) { item in
      NavigationStack {
        Thread(api: api, path: "conversations/" + item.id + "/messages", name: name)
      }
    }
  }
}
struct Support: View {
  let api: API
  var body: some View {
    SheetContent {
      NavigationLink("My tickets") { Inbox(api: api, path: "tickets") }
      Remote(api: api, path: Configuration.path) { (config: Configuration) in
        let s = config.support
        if let hours = s.hours { Text(hours) }
        if let mail = URL(string: "mailto:" + s.email) { Link(s.email, destination: mail) }
        if let phone = URL(string: "tel:" + s.phone.filter { $0.isNumber || $0 == "+" }) {
          Link(s.phone, destination: phone)
        }
        if let wa = s.whatsapp, let url = URL(string: "https://wa.me/" + wa.filter { $0.isNumber })
        {
          Link("WhatsApp", destination: url)
        }
      }
    }.navigationTitle("Help and support")
  }
}
struct NewTicket: View {
  let api: API
  @Environment(\.dismiss) var dismiss
  @State private var fields = ["category": "ORDER"]
  var body: some View {
    NavigationStack {
      SheetContent {
        Picker("Category", selection: $fields.field("category")) {
          ForEach(
            [
              "ORDER", "PAYMENT", "DELIVERY", "ACCOUNT", "VERIFICATION", "APP_ISSUE", "COMPLAINT",
              "REFUND", "URGENT_CROP", "OTHER",
            ], id: \.self
          ) {
            Text(LocalizedStringKey($0.replacingOccurrences(of: "_", with: " ").capitalized)).tag(
              $0)
          }
        }
        TextField("Subject", text: $fields.field("subject"))
        TextField("Order code (optional)", text: $fields.field("orderCode"))
        TextField("Describe the issue", text: $fields.field("message"), axis: .vertical)
        Submit(label: "Submit ticket", confirm: true) {
          _ = try await api.send("tickets", fields)
          dismiss()
        }
      }.navigationTitle("New ticket").toolbar { Button("Cancel") { dismiss() } }
    }
  }
}
