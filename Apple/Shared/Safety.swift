import SwiftUI

/// "Report or block" for a listing or a chat.
struct SafetyMenu: View {
  @Environment(\.dismiss) private var dismiss
  let api: API
  let subject: [String: String]
  var wide = false
  @State private var choosing = false
  @State private var confirming = false
  @State private var message = ""
  private let reasons = [
    ("SPAM", "Spam"), ("FRAUD", "Fraud or a fake listing"), ("ABUSE", "Abusive or threatening"),
    ("INAPPROPRIATE", "Inappropriate content"), ("OTHER", "Something else"),
  ]
  var body: some View {
    Menu {
      Button("Report") { choosing = true }
      Button("Block this person", role: .destructive) { confirming = true }
    } label: {
      Label("Report or block", systemImage: "exclamationmark.shield")
        .frame(maxWidth: wide ? .infinity : nil, alignment: .leading).contentShape(Rectangle())
    }
    .confirmationDialog("Report", isPresented: $choosing, titleVisibility: .visible) {
      ForEach(reasons, id: \.0) { value, label in
        Button(LocalizedStringKey(label)) {
          run("reports", ["reason": value], then: "Report sent. Our team will review it.")
        }
      }
    }
    .confirmationDialog("Block this person?", isPresented: $confirming, titleVisibility: .visible) {
      Button("Block", role: .destructive) { run("blocks", [:], then: nil) }
    } message: {
      Text("You won’t see each other’s messages or listings. You can unblock them from your account.")
    }
    .alert(
      "Report or block",
      isPresented: Binding(get: { !message.isEmpty }, set: { _ in message = "" })
    ) {
      Button("OK") {}
    } message: {
      Text(LocalizedStringKey(message))
    }
  }
  private func run(_ path: String, _ extra: [String: String], then done: String?) {
    Task {
      do {
        _ = try await api.send(path, subject.merging(extra) { old, _ in old })
        if let done { message = done } else { dismiss() }
      } catch { message = error.localizedDescription }
    }
  }
}

struct BlockedPeople: View {
  struct Person: Decodable, Identifiable { let id, name: String }
  let api: API
  @State private var version = 0
  var body: some View {
    SheetContent {
      Remote(api: api, path: "blocks") { (people: [Person]) in
        if people.isEmpty { Text("You haven’t blocked anyone.") }
        ForEach(people) { person in
          LabeledContent(person.name) {
            Submit(label: "Unblock") {
              _ = try await api.send("blocks/" + person.id, method: "DELETE")
              version += 1
            }
          }
        }
      }.id(version)
    }.navigationTitle("Blocked people")
  }
}

struct DeleteAccount: View {
  let api: API
  let done: () -> Void
  @State private var password = ""
  var body: some View {
    SheetContent {
      Text(
        "This erases your personal details and documents and cannot be undone. Past order and payment records are kept without your identity."
      )
      SecureField("Password", text: $password).textContentType(.password)
      Submit(label: "Delete permanently", confirm: true) {
        _ = try await api.send("me/delete", ["password": password])
        done()
      }.disabled(password.isEmpty)
    }.navigationTitle("Delete account")
  }
}

struct Terms: View {
  var body: some View {
    SheetContent {
      Text("You must be 18 or older to use Uzhavan.")
      Text(
        "Post only your own, truthful listings. Do not post abusive, fraudulent, illegal or offensive content."
      )
      Text(
        "There is no tolerance for objectionable content or abusive users. We remove such content and close the accounts that post it."
      )
      Text("You can report or block any listing or chat. We review reports within 24 hours.")
    }.navigationTitle("Terms of use")
  }
}
