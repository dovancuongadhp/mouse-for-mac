# Mouse for Mac

A lightweight, native macOS mouse utility built with **Swift 5.9+** and **SwiftUI** (macOS 13.0+).

## Features

| Tab | Capabilities |
|-----|--------------|
| **General** | Master enable, Launch at Login, Menu Bar extra |
| **Buttons** | Remap Button 4 / Button 5 → system actions or custom shortcuts |
| **Scrolling** | Reverse mouse scroll (independent of smoothness), optional smooth scrolling, wheel speed |
| **Gaming** | Cursor lock to one display — hotkey or auto-lock on selected apps |

## Requirements

- macOS 13.0 Ventura or later
- Xcode 15+
- **Accessibility** permission

## Build & Run

```bash
open MouseUtility.xcodeproj
```

1. Select the **MouseUtility** scheme (product name: **Mouse for Mac**).
2. Choose your Team under **Signing & Capabilities**.
3. **Do not enable App Sandbox** — required for `CGEventTap`.
4. Press **⌘R**.
5. Grant Accessibility: **System Settings → Privacy & Security → Accessibility → Mouse for Mac**.

### CLI

```bash
xcodebuild -project MouseUtility.xcodeproj -scheme MouseUtility -configuration Release build
```

## Notes

- Scroll remaps apply only to discrete external mouse wheels (`scrollWheelEventIsContinuous == 0`). Trackpad Natural Scrolling is untouched.
- Pointer speed is never modified.
- ⌘Q hides the window and keeps the menu bar; turn **Enable** off, then Quit to fully exit.
- If side buttons do nothing and you use **Logi Options+**, set those buttons to Disabled/Generic there first.

## License

MIT
