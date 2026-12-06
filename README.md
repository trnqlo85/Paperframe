# Paperframe

A lightweight layout printing tool for macOS.

Paperframe makes it effortless to frame photos and artwork at exact centimeter and millimeter dimensions and print them natively at **300 DPI**, either one image per page or two photos side by side (**2× A5 on A4** and **2× A4 on A3**).

![Paperframe 2-Up Layout Demo](docs/demo.gif)

## Features

- **1-Up & 2-Up Print Layouts**: Switch between **Single**, **2× A5 on A4** (`14.85 × 21.0 cm` / `148.5 × 210 mm` each, ideal for `15 × 21 cm` prints), and **2× A4 on A3** (`21.0 × 29.7 cm` / `210 × 297 mm` each) from the top toolbar.
- **Exact cm & mm Dimensions & Live Rulers (`⌘R`)**: View live paper and active slot dimensions in both centimeters (`cm`) and millimeters (`mm`) in the sidebar and empty slots, plus Photoshop-style horizontal and vertical millimeter/centimeter rulers along the top and left edges of the sheet with live cursor hairlines (click the top-left `mm` / `cm` corner to switch units, or press `⌘R` to toggle).
- **Precision Framing & Scaling**: Drag to pan, scroll to zoom, nudge in `0.5 mm` or `5 mm` steps, or fine-tune scale in exact **1% increments** with the `−` and `+` buttons.
- **Individual Slot Delete & Reset All**: Hover or select any slot and click the `×` button or press `Delete` / `Backspace` on your keyboard to clear just that photo without disturbing the other half, or click **Reset All** (`⇧⌘R`) to clear everything back to defaults.
- **Essential Image Adjustments**: Left-sidebar sliders and `−` / `+` fine-tuning step buttons for **Brightness**, **Contrast**, **Vibrance** (skin-tone-safe smart color boost), a one-click **Black & White** toggle, and quick **Reset** buttons.
- **Photo Enhance (Free Offline + Optional Gemini AI Restore)**:
  - **Auto Enhance (Free)**: Instant, 100% offline photo enhancement powered by macOS Core Image (auto-balances exposure, contrast, color, noise, and print sharpness with zero setup).
  - **AI Restore (Gemini)**: Optional one-click restoration using your own Gemini API key (`gemini-nano-banana-2.1` at `2K` or `4K`) to clean up and sharpen old, blurry, or low-resolution photos for 300 DPI printing while preserving faces, composition, and colors.
  - **Revert to Original**: One-click undo right below Enhance to restore your untouched original photo anytime.
- **Swap, Duplicate & Multi-Sheet Batches**: Copy a slot into the other half (**Duplicate**), swap halves (`Swap ⇄`), or build multi-sheet batches.
- **Print Guides**: Live **paper trim** (orange), **center cut line** (amber), and **safe margin** (blue) guides on screen, automatically hidden when printing or exporting.
- **Multilanguage UI**: Uses your macOS system language by default and lets you switch anytime from the bottom of the left sidebar between **System Default**, **English**, **Spanish**, **German**, **French**, **Italian**, and **Portuguese**.
- **Built-In Update Notifications**: Checks GitHub Releases once per day (optional, toggleable in the menu bar) and shows an in-app download banner when a newer version is published.
- **Lightweight Native App**: Built with Swift, Cocoa, Core Image, and WebKit with zero Electron overhead.

## Preview & Print vs. Direct Print (`Cmd + P`)

Solving macOS print-sizing friction was one of the main reasons Paperframe was created.

When you print an image directly from Apple **Preview**, macOS often applies automatic **Scale to Fit** sizing, reserves non-printable **hardware margins**, or recalculates DPI around page borders. Even a carefully sized photo can come out slightly smaller than expected or shifted off-center.

Paperframe avoids that problem by giving you two distinct workflows:

1. **Preview & Print (`⇧⌘P`)**: Exports the already-composed 300 DPI sheet and opens it in Apple Preview. This is featured first in the sidebar for times when you want to print using **printer paper adjustment presets** (such as Matte, Ultra Glossy, or ICC profiles) or fine-tune driver-specific print dialog options on top of your finished layout.
2. **Direct Print (`⌘P`) inside Paperframe**: Composes a true **300 DPI** page at your exact millimeter dimensions, sets zero margins and `1.0` scaling in `NSPrintInfo`, and sends the layout straight to the macOS print dialog so `148.5 × 210 mm` prints at true physical size.

## Screenshots

### 2× A5 on A4 Landscape
![2× A5 on A4 Layout](docs/screenshot-2up-a5.png)

### 2× A4 on A3 with Independent Framing & Adjustments
![2× A4 on A3 Layout](docs/screenshot-2up-a4-a3.png)

### Single-Page Framing (A4 Portrait)
![Single Page A4 Framing](docs/screenshot-single.png)

## Download & Install

Pre-built macOS `.dmg` installers are available on the [GitHub Releases](https://github.com/trnqlo85/Paperframe/releases) page for both Mac architectures:

- **Apple Silicon Macs (M1, M2, M3, M4+)**: Download `Paperframe-v1.1.0-arm64.dmg`
- **Intel Macs (x86_64)**: Download `Paperframe-v1.1.0-x86_64.dmg`

Open the `.dmg` and drag **Paperframe.app** into your **Applications** folder.

> **First Launch Note (Ad-Hoc Signed App)**: Paperframe is ad-hoc signed without a paid Apple Developer ID certificate. If macOS says the app cannot be opened from an unidentified developer, right-click `Paperframe.app` in Applications, choose **Open**, and confirm **Open**, or run:
> ```bash
> xattr -cr /Applications/Paperframe.app
> ```

### Build from Source

Requirements: macOS 14.0+ and Xcode Command Line Tools (`swiftc`).

```bash
git clone https://github.com/trnqlo85/Paperframe.git
cd Paperframe
./build.sh
```

This compiles `Paperframe` for your Mac's architecture, packs the app icon, and installs `/Applications/Paperframe.app`.

To build both Apple Silicon (`arm64`) and Intel (`x86_64`) `.dmg` installers locally:

```bash
./package-dmg.sh
```

## Privacy & Network Access

Paperframe works offline by default (including framing, adjustments, 300 DPI printing/PNG export, and Core Image **Auto Enhance**). Optional network requests happen only in two places:

1. **GitHub Releases Update Check**: Checks `api.github.com` at most once every 24 hours on launch to notify you when a newer version is available. You can turn this off anytime from **Paperframe > Check for Updates Automatically** in the menu bar.
2. **Gemini AI Restore (Optional)**: Sends a photo to the Google Gemini API (`generativelanguage.googleapis.com`) only when you explicitly click **AI Restore (Gemini)** using your own Gemini API key saved privately in `~/Library/Application Support/Paperframe/config.json`. Note that Google requires a billing-enabled project in Google AI Studio for Gemini image-editing models.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘O` | Open images |
| `⇧⌘P` | Preview & Print (open current sheet in macOS Preview) |
| `⌘P` | Direct Print (300 DPI native dialog) |
| `⌘S` | Save current sheet as 300 DPI PNG |
| `⇧⌘R` | Reset All (clear slots and restore defaults) |
| `⌘R` | Show or hide top and left millimeter/centimeter rulers |
| `Delete` / `Backspace` | Delete photo from the active slot |
| `1` / `2` | Switch between Slot 1 and Slot 2 (in 2-Up mode) |
| `Arrow keys` | Nudge active photo by `0.5 mm` (`Shift` + Arrow for `5 mm`) |
| `Scroll wheel` | Zoom active photo |
