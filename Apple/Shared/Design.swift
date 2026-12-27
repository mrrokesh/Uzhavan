import SwiftUI

enum Palette {
  static let ink = Color(red: 0.075, green: 0.20, blue: 0.19)
  static let jade = Color(red: 0.015, green: 0.37, blue: 0.31)
  static let rust = Color(red: 0.69, green: 0.23, blue: 0.065)
  static let accent = roles.count == 1 ? rust : jade
  static let paper = Color(red: 0.985, green: 0.977, blue: 0.945)
  static let sky =
    roles.count == 1
    ? Color(red: 1, green: 0.89, blue: 0.74) : Color(red: 0.82, green: 0.93, blue: 0.88)
  static let soft =
    roles.count == 1
    ? Color(red: 1, green: 0.92, blue: 0.84) : Color(red: 0.87, green: 0.95, blue: 0.9)
  static let gold = Color(red: 1, green: 0.71, blue: 0.22)
}

// A 400 × 180 landscape drawn in layers from the sky to the near field.
struct Fields: View {
  var driver = false
  var body: some View {
    Canvas { ctx, size in
      ctx.scaleBy(x: size.width / 400, y: size.height / 180)
      let teal = Palette.jade
      let pine = Palette.ink
      let butter = Color(red: 1, green: 0.95, blue: 0.77)
      let grass = Color(red: 0.56, green: 0.74, blue: 0.30)
      let clay = Color(red: 0.88, green: 0.33, blue: 0.16)
      func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
      }
      func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
      }
      func shape(_ points: [CGPoint], _ color: Color) {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
      }
      func hill(_ left: CGFloat, _ mid: CGFloat, _ right: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: .init(x: 0, y: left))
        p.addQuadCurve(to: .init(x: 400, y: right), control: .init(x: 200, y: mid))
        p.addLine(to: .init(x: 400, y: 180))
        p.addLine(to: .init(x: 0, y: 180))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
      }
      oval(242, 17, 85, 85, Palette.gold)
      for (x, y) in [(CGFloat(40), CGFloat(42)), (335, 26), (160, 61)] {
        oval(x, y, 54, 5, .white.opacity(0.9))
        oval(x + 14, y - 6, 23, 10, .white.opacity(0.9))
      }
      for x: CGFloat in [110, 127, 148] {
        let y: CGFloat = x == 127 ? 24 : 32
        var p = Path()
        p.move(to: .init(x: x, y: y))
        p.addQuadCurve(to: .init(x: x + 6, y: y + 4), control: .init(x: x + 4, y: y))
        p.addQuadCurve(to: .init(x: x + 12, y: y), control: .init(x: x + 8, y: y))
        ctx.stroke(p, with: .color(pine), lineWidth: 1.4)
      }
      hill(70, 36, 126, teal.opacity(0.26))
      hill(110, 118, 46, teal.opacity(0.54))
      hill(80, 146, 68, teal)
      hill(92, 72, 140, grass)
      func tree(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat) {
        oval(x - 8, y - height, 16, height - 6, pine)
        rect(x - 1, y - height * 0.5, 2, height * 0.5, pine)
      }
      tree(44, 98, 51)
      tree(63, 98, 36)
      tree(324, 105, 59)
      tree(343, 106, 42)
      rect(225, 81, 60, 29, butter)
      shape(
        [.init(x: 221, y: 82), .init(x: 238, y: 61), .init(x: 269, y: 61), .init(x: 286, y: 82)],
        clay)
      rect(268, 80, 34, 30, .white)
      shape([.init(x: 263, y: 81), .init(x: 285, y: 61), .init(x: 306, y: 81)], .white)
      shape(
        [.init(x: 238, y: 61), .init(x: 285, y: 61), .init(x: 264, y: 82), .init(x: 221, y: 82)],
        clay)
      rect(279, 89, 12, 21, pine)
      rect(235, 89, 8, 8, teal)
      rect(249, 89, 8, 8, teal)
      hill(116, 79, 121, butter)
      hill(124, 87, 129, Palette.gold)
      for i in -6...6 {
        let x = CGFloat(i)
        shape(
          [
            .init(x: 200 + x * 14, y: 108 + abs(x)), .init(x: 190 + x * 55, y: 180),
            .init(x: 222 + x * 55, y: 180),
          ], grass)
      }
      hill(104, 126, 220, teal)
      hill(195, 160, 105, teal)
      hill(139, 175, 143, pine)
      if driver {
        rect(90, 82, 56, 29, butter)
        rect(146, 91, 24, 20, clay)
        rect(152, 94, 14, 8, pine)
        for x: CGFloat in [96, 148] {
          oval(x, 105, 15, 15, pine)
          oval(x + 4, 109, 7, 7, butter)
        }
      }
    }.accessibilityHidden(true)
  }
}

struct SoftFieldStyle: TextFieldStyle {
  func _body(configuration: TextField<Self._Label>) -> some View {
    configuration
      .padding(.horizontal, 13)
      .padding(.vertical, 11)
      .background(Palette.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
  }
}

struct SheetContent<Content: View>: View {
  @ViewBuilder let content: () -> Content
  var body: some View {
    List {
      content().listRowSeparator(.hidden).listSectionSeparator(.hidden)
    }
    .textFieldStyle(SoftFieldStyle())
    .listStyle(.insetGrouped).listSectionSpacing(16)
    .scrollContentBackground(.hidden).background(Palette.paper.ignoresSafeArea())
    .environment(\.defaultMinListRowHeight, 52)
    .scrollDismissesKeyboard(.interactively)
    .toolbarBackground(Palette.paper, for: .navigationBar)
    .tint(Palette.accent)
  }
}
struct MenuTile: View {
  let name: String
  var body: some View {
    let icons = [
      "Edit profile": "person.crop.circle", "Verification": "checkmark.shield",
      "Farm dashboard": "leaf", "Local demand": "chart.line.uptrend.xyaxis", "Payouts": "banknote",
      "Truck and earnings": "truck.box", "Saved crops": "bookmark", "Following": "heart",
      "Uzhavan Plus": "star", "Messages": "bubble.left.and.bubble.right", "Notifications": "bell",
      "Announcements": "megaphone", "Help and support": "lifepreserver", "Ask Uzhavan": "sparkles",
    ]
    HStack(spacing: 12) {
      Image(systemName: icons[name] ?? "circle").frame(width: 34, height: 34).foregroundStyle(
        Palette.accent
      ).background(Palette.soft, in: RoundedRectangle(cornerRadius: 11))
      Text(LocalizedStringKey(name)).font(.body.weight(.medium)).foregroundStyle(Palette.ink)
    }
  }
}
struct ProfileCard: View {
  let user: User
  var body: some View {
    HStack(spacing: 14) {
      Text(String(user.name.prefix(1)).uppercased()).font(.largeTitle.bold()).frame(
        width: 56, height: 56
      ).background(Palette.gold, in: Circle()).foregroundStyle(Palette.ink)
      VStack(alignment: .leading, spacing: 4) {
        Text(LocalizedStringKey(user.role.capitalized)).font(.caption.bold()).foregroundStyle(
          Palette.gold)
        Text(user.name).font(.title2.bold())
        Text(user.email).font(.subheadline).textSelection(.enabled)
      }
      Spacer()
    }.padding(18).foregroundStyle(.white).background(
      Palette.ink, in: RoundedRectangle(cornerRadius: 24))
  }
}

struct RecordCard: View {
  @Environment(\.locale) private var locale
  let item: Item
  var detail: Bool = false
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if item.title != nil {
        Color.clear.frame(height: 180).overlay { item.photo }.clipped()
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(
            LocalizedStringKey(
              item.listed == false
                ? "Hidden" : item.status.replacingOccurrences(of: "_", with: " ").capitalized)
          )
          .font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 5).foregroundStyle(
            Palette.accent
          ).background(Palette.soft, in: Capsule())
          Spacer()
          if let code = item.code {
            Text(code).font(.caption.monospaced()).foregroundStyle(.secondary)
          }
          if !detail {
            Image(systemName: "arrow.up.right").font(.subheadline.bold()).foregroundStyle(
              Palette.accent)
          }
        }
        if let from = item.pickup, let to = item.destination {
          VStack(alignment: .leading, spacing: 10) {
            Label(from, systemImage: "circle.circle").font(.headline)
            Label(to, systemImage: "mappin.and.ellipse").font(.headline)
          }.symbolRenderingMode(.hierarchical)
        } else {
          HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringKey(item.name)).font(.title2.bold())
            Spacer()
            if let price = item.finalPricePerKg ?? item.pricePerKg ?? item.crop?.pricePerKg {
              Text("₹\(price)/kg").font(.headline).foregroundStyle(Palette.accent)
            }
          }
        }
        if let farm = item.farm {
          Label(farm.name + " · " + farm.district, systemImage: "mappin").font(.subheadline)
        }

        HStack {
          if let kg = item.quantityKg ?? item.order?.quantityKg {
            Label("\(kg) kg", systemImage: "shippingbox")
          } else if item.expectedKg != nil {
            Label("\(item.available) kg available", systemImage: "basket")
          } else {
            Label(item.order?.product ?? locale.appText("Trip"), systemImage: "truck.box")
          }
          Spacer()
          if let total = item.totalPayable ?? item.total ?? item.value {
            Text("₹\(total)").bold()
          } else if let date = item.harvestDate {
            Label(date, systemImage: "calendar")
          }
        }.font(.footnote.weight(.medium)).foregroundStyle(Palette.ink.opacity(0.78))
      }.padding(17)
    }.foregroundStyle(Palette.ink).background(.white).clipShape(RoundedRectangle(cornerRadius: 24))
      .shadow(color: Palette.ink.opacity(0.065), radius: 9, y: 4)
  }
}

enum Stock {
  static let cache = NSCache<NSString, UIImage>()
  static func image(_ key: String?) -> Image {
    let key = key ?? "farm"
    if let photo = cache.object(forKey: key as NSString) { return Image(uiImage: photo) }
    guard let path = Bundle.main.path(forResource: key, ofType: "jpg"),
      let photo = UIImage(contentsOfFile: path)
    else { return Image(systemName: "leaf") }
    cache.setObject(photo, forKey: key as NSString)
    return Image(uiImage: photo)
  }
}

struct Overview: View {
  let label: LocalizedStringKey
  let value: String
  let icon: String
  var body: some View {
    HStack(spacing: 16) {
      Image(systemName: icon).font(.title2).frame(width: 48, height: 48).background(
        Palette.gold, in: Circle()
      ).foregroundStyle(Palette.ink)
      VStack(alignment: .leading, spacing: 5) {
        Text(label).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.85))
        Text(value).font(.title2.bold()).monospacedDigit()
      }
      Spacer()
    }.padding(18).foregroundStyle(.white).background(
      Palette.ink, in: RoundedRectangle(cornerRadius: 20)
    )
    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
  }
}
