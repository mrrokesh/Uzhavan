# Uzhavan iOS test results

## 17 December 2026 · Multilingual forms

Both apps passed all 9 targeted checks on the connected iPhone 15 using local test data. These covered five language checks, both app launches and navigation, buyer market and farmer pricing. Both apps then launched normally without fixtures.

On the iPhone 17 Pro simulator, 16 of 18 tests passed on the first run. Booking and checkout passed on rerun after scoping duplicate button labels to the confirmation sheet. All 432 catalog keys passed Tamil and Tanglish validation. This checks coverage and formatting, not linguistic accuracy.

## Earlier illustrated design

17 December 2026 · Illustrated UI redesign · Xcode Smoke scheme · Debug · 13 passed on each destination, zero failures

| XCTest | iPhone 15 | iPhone 17 Pro simulator |
|---|---:|---:|
| testBuyer | Pass · 10.929 s | Pass · 10.510 s |
| testPartner | Pass · 10.910 s | Pass · 9.736 s |
| testAssistant | Pass · 14.521 s | Pass · 14.526 s |
| testBuyerBooking | Pass · 15.767 s | Pass · 15.450 s |
| testBuyerCheckout | Pass · 12.872 s | Pass · 13.281 s |
| testBuyerMarket | Pass · 17.563 s | Pass · 19.947 s |
| testDriver | Pass · 14.619 s | Pass · 14.691 s |
| testDriverBusiness | Pass · 9.075 s | Pass · 9.940 s |
| testFarmer | Pass · 12.645 s | Pass · 13.223 s |
| testFarmerAccount | Pass · 12.935 s | Pass · 13.845 s |
| testFarmerPricing | Pass · 15.191 s | Pass · 14.082 s |
| testMessages | Pass · 10.832 s | Pass · 11.731 s |
| testSupport | Pass · 15.210 s | Pass · 16.273 s |

The tests used isolated local responses. Checkout stopped at the offline payment screen. The verification and payout tests checked form access without submitting documents or bank details. The sign-in tests checked navigation and controls without sending codes. See [test source](Tests/Smoke.swift) for each assertion.

Both signed development apps launched normally after testing. Both unsigned Release builds compiled. No App Store distribution, live payment, bank transfer, real message, remote push delivery, camera or biometric test was performed. These results do not certify every Android workflow.
