# Uzhavan for iPhone

Open `Uzhavan.xcodeproj` in Xcode. Choose **Partner** for Uzhavan (farmers and drivers) or **Buyer** for Uzhavan Buy. Both require iOS 17 or later. The apps use SwiftUI and the existing production API. They install side by side using the Android projects’ configured iOS identifiers. No Metro server or React Native runtime is required.

The project includes shared schemes. After adding source files or changing `project.yml`, run `xcodegen generate` from this directory. Photos in the apps are original artwork from `Artwork/draw.swift`. The two asset catalogs contain the app-specific icons.

## Interface

Both apps use a light appearance. The partner app uses teal accents and the buyer app uses burnt orange. The field illustration, color definitions, record cards, account header and shared list styling live in `Shared/Design.swift`. The artwork is drawn with SwiftUI Canvas. The screenshots below use sample data.

[Partner login](Previews/Uzhavan.png) · [Buyer login](Previews/UzhavanBuy.png) · [Marketplace](Previews/BUYER.png) · [Listings](Previews/FARMER.png) · [Driver jobs](Previews/DRIVER.png)

## Finding the workflows

| Role | Where to look |
|---|---|
| Buyer | Market includes suggestions, search, shopping location, filters and crop details. Open a crop to contact the farm, save, follow or request a quantity. Account contains saved and followed crops. |
| Buyer | Requests handles changes, cancellations and offers. Open an order to pay, change destination, arrange private transport, compare trucks, book and track delivery. Delivered orders provide reviews. |
| Farmer | Listings has the add button, photo selection, drafts and editing. Requests includes buyer contact and pricing. Account contains the farm dashboard, local demand and payout ledger. |
| Driver | Account contains availability, vehicle details and earnings. Jobs includes acceptance and decline. Trips includes pickup, loading, transit, cancellation before loading and delivery proof. |
| Shared | Account contains profile editing, document verification, announcements, notifications, support tickets, the assistant, language and app locking. Buyer and farmer accounts also have messaging. |

The SwiftUI app delegates the camera to the native iOS picker and directions to Apple Maps. Razorpay supplies its own checkout inside WebKit. The backend creates payment orders, sets the charge amount and verifies payment signatures. Push registration uses APNs and the existing Expo push relay. Push delivery depends on credentials for each bundle in the relay.

## Language selection

Choose **English**, **தமிழ்** or **Tanglish** at sign-in or under Account → Preferences → Language. Each app remembers its own choice. The names of the three options stay fixed. Tanglish uses Tamil written in Latin letters (`ta-Latn`). The language affects labels and options. User content, proper names, provider screens, free-form server messages and iOS system dialogs can remain in their original language.

The translations are in `Shared/Localizable.xcstrings`. Run `python3 check_localizations.py` from Apple to check for missing entries, mismatched format arguments, Tamil script in Tanglish strings and accidentally translated language names. The Languages UI tests use separate preferences so they cannot overwrite the user's chosen app language.

## Tests

Select the **Smoke** scheme and run Product → Test with a simulator or unlocked paired iPhone. `Tests/Smoke.swift` launches each target with an explicit debug-only environment variable. Signed-out tests skip saved sessions, and role tests use local JSON records in `Shared/TestData.swift`. Unrecognized API routes throw in fixture mode. The payment provider, push registration and production API are excluded from the test flows. A normal launch has no fixture variable. Release builds omit the fixture code.

These UI tests cover navigation and selected client requests. Static records do not reproduce the backend’s state transitions. The suite does not certify live credentials, remote notifications, camera capture, biometric authentication, uploads, transfers, settlement or the payment gateway. Use a configured staging service and test accounts for those integration checks. Normal app actions use live data.
