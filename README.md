# Paperframe

A lightweight layout printing tool for macOS.

Paperframe makes it effortless to frame photos and artwork at exact millimeter dimensions and print them natively at **300 DPI** — either one image per page or two photos side-by-side (**2× A5 on A4** and **2× A4 on A3**).

![Paperframe 2-Up Layout Demo](docs/demo.gif)

## Features

- **1-Up & 2-Up Print Layouts**: Switch between **Single**, **2× A5 on A4** (`148.5 × 210 mm` each, ideal for `15 × 21 cm` prints), and **2× A4 on A3** (`210 × 297 mm` each) right from the canvas toolbar.
- **Two-Click Slot Filling**: Click either half of a 2-Up sheet to pick an image, drop files straight onto a slot, or click **Duplicate** to print two identical copies on one page.
- **Independent Per-Slot Editing**: Click or drag either half to select it and independently adjust **Scale**, **Rotation**, **Nudge / Pan (mm)**, **Fill / Fit / Center**, and **Quick Lettering** — cleanly clipped at the center cut line so images never bleed across halves.
- **Swap & Multi-Sheet Batches**: Swap Slot 1 and Slot 2 in one click (`Swap ⇄`), or add multiple sheets and browse them in the page bar.
- **Print Guides**: Live **paper trim** (orange), **center cut line** (amber), and **safe margin** (blue) guides on screen — automatically hidden when printing or exporting.
- **Native macOS 300 DPI Output**: Prints directly via the native macOS print dialog (supporting all printer presets like Matte / Ultra Glossy), opens in Preview, or exports crisp 300 DPI PNGs.
- **Lightweight Native App**: Built with Swift, Cocoa, and WebKit — zero Electron overhead.

## Screenshots

### 2× A5 on A4 Landscape
![2× A5 on A4 Layout](docs/screenshot-2up-a5.png)

### 2× A4 on A3 with Independent Framing & Caption
![2× A4 on A3 Layout](docs/screenshot-2up-a4-a3.png)

### Single-Page Framing (A4 Portrait)
![Single Page A4 Framing](docs/screenshot-single.png)

## Build & Install

Requirements: macOS 14.0+ (Apple Silicon) and Xcode Command Line Tools (`swiftc`).

```bash
git clone https://github.com/trnqlo85/Paperframe.git
cd Paperframe
./build.sh
```

This compiles `Paperframe`, packs the app icon, and installs `/Applications/Paperframe.app`.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘O` | Open images |
| `⌘P` | Print (300 DPI native dialog) |
| `⌘S` | Save current sheet as 300 DPI PNG |
| `1` / `2` | Switch between Slot 1 and Slot 2 (in 2-Up mode) |
| `Arrow keys` | Nudge active photo by `0.5 mm` (`Shift` + Arrow for `5 mm`) |
| `Scroll wheel` | Zoom active photo |
