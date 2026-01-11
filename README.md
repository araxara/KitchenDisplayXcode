# Kitchen Display System - Xcode Project

Multi-platform Kitchen Display System for macOS and iPadOS with TestFlight support.

## Features

- ✅ Universal app (iPad + Mac)
- ✅ iPad Simulator support
- ✅ TestFlight ready
- ✅ Landscape orientation optimized
- ✅ Square API integration

## Requirements

- Xcode 15.0 or later
- macOS 14.0 Sonoma or later
- iPadOS 17.0 or later

## Setup Instructions

### 1. Open the Project

```bash
cd KitchenDisplayXcode
open KitchenDisplay.xcodeproj
```

### 2. Configure Signing (Required for iPad/TestFlight)

1. Select the **KitchenDisplay** target in Xcode
2. Go to **Signing & Capabilities** tab
3. Check **Automatically manage signing**
4. Select your **Team** from the dropdown
5. Xcode will automatically generate a bundle ID (or use: `com.ehotpot.kitchendisplay`)

### 3. Run on Different Platforms

**macOS:**
- Select "My Mac" as destination
- Press Cmd+R to run

**iPad Simulator:**
- Select any iPad simulator (e.g., "iPad Pro 12.9-inch")
- Press Cmd+R to run

**Physical iPad:**
- Connect your iPad via USB
- Select your iPad as destination
- Press Cmd+R to run

### 4. TestFlight Distribution

#### A. Archive the App

1. Select **Any iOS Device (arm64)** as destination
2. Menu: **Product → Archive**
3. Wait for archive to complete

#### B. Distribute to TestFlight

1. In the Archives window, click **Distribute App**
2. Select **TestFlight & App Store**
3. Click **Next** through the dialogs
4. Upload to App Store Connect
5. Wait for processing (10-30 minutes)

#### C. Add Testers

1. Go to [App Store Connect](https://appstoreconnect.apple.com)
2. Select your app
3. Go to **TestFlight** tab
4. Add internal or external testers
5. Testers will receive email with TestFlight link

## Build Configurations

The project is configured to build for:

- **macOS**: 14.0+
- **iPadOS**: 17.0+
- **iPhone**: Not supported (iPad-only for iOS)

## Entitlements

The app has these capabilities:
- Network access (for Square API)
- App Sandbox
- User-selected file access

## Troubleshooting

### Code Signing Error

If you see "No signing identity found":
1. Open Xcode Preferences → Accounts
2. Add your Apple ID
3. Download certificates
4. Select your team in project settings

### iPad Simulator Not Showing

If iPad simulators don't appear:
1. Xcode → Settings → Platforms
2. Download iOS simulators
3. Restart Xcode

### Network Requests Failing

The app requires network access for Square API:
- Info.plist is configured with NSAppTransportSecurity
- Entitlements include network.client
- Make sure to run on device/simulator (not Mac Designed for iPad)

## File Structure

```
KitchenDisplay.xcodeproj/          # Xcode project file
KitchenDisplay/
  ├── KitchenDisplaySystemApp.swift  # App entry point
  ├── KitchenDisplaySystem.swift     # Main code
  ├── Assets.xcassets/               # App icon and assets
  ├── Info.plist                     # App configuration
  └── KitchenDisplay.entitlements    # Security capabilities
```

## Updating the Code

To update the app:
1. Edit `KitchenDisplay/KitchenDisplaySystem.swift`
2. Press Cmd+B to build
3. Press Cmd+R to run

## App Store Submission

For App Store release (after TestFlight testing):
1. Archive the app
2. Distribute → App Store
3. Complete App Store Connect listing
4. Submit for review

## Support

For issues:
- Check Console.app for debug logs
- Enable Debug Logging in settings
- Test on simulator before device
