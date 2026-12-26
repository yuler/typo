# Typo for iOS

Minimal native SwiftUI + WidgetKit companion app for reviewing distilled writing mistakes and vocabulary cards from Typo Cloud.

## Features

- **Passive Daily Deck**: Max 3–5 curated, privacy-desensitized cards per day (~30 seconds, no review debt) with `Remember`, `Again`, and `Dismiss` actions.
- **Lock Screen & Home Screen Widgets**: WidgetKit extension rotating today's cards from the shared App Group cache (`group.cc.yuler.typo`).
- **Quick Refine**: Standalone in-app text refinement that immediately extracts review cards (`POST /api/v1/review_cards/distill`).
- **Local Daily Reminder**: Zero-ops local notification via `UNUserNotificationCenter` (no APNs server required).

## Setup

Requires Xcode 16+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
# Generate Typo.xcodeproj
mise run ios:gen

# Run TypoCore unit tests
mise run ios:test
```

Open `ios/Typo.xcodeproj` in Xcode, select your Apple Developer Team in Signing & Capabilities, and run on Simulator or deploy via TestFlight.
