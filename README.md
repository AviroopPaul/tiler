# Tiler

A very small macOS menu-bar app that tiles the focused window into halves or quarters.

- **Memory:** about 13 MB physical footprint, 0% CPU when idle.
- **How it works:** Carbon global hotkeys (no event tap, no polling) and the Accessibility API.
- **Code:** one file, `Sources/main.swift`. No Xcode project.

## Shortcuts (Ctrl + Option + key)

| Key | Tile |
|---|---|
| ← → ↑ ↓ | Left / right / top / bottom half |
| U I J K | Top-left / top-right / bottom-left / bottom-right quarter |
| Return | Maximize |

## Build and install

```
./build.sh
```

This builds `build/Tiler.app`, copies it to `/Applications`, and starts it.

The app icon is `Resources/AppIcon.icns`. To draw it again, run `swift scripts/make-icon.swift build/AppIcon.iconset`, then `iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns`.

## First run

1. Allow Tiler in **System Settings → Privacy & Security → Accessibility**.
2. To start Tiler at login, open the menu-bar icon and select **Launch at Login**.

The app gets an ad-hoc signature with a bundle-ID designated requirement, so the Accessibility grant stays after a rebuild.
