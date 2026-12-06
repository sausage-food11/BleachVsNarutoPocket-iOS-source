# BleachVsNarutoPocket — iOS (iPhone XS Max) port

Complete port of **死神VS火影 Pocket** (the C++/SDL3/Pocket2D remake of 5DPLAY's
*Bleach vs Naruto* — **not** the Flash SWF, not Unity, not an APK) to a native
iOS application, built entirely on GitHub Actions macOS runners. No personal
Mac, no jailbreak, fully offline, all original assets embedded in the IPA.

**Sources used (only these):**
- Game: https://github.com/qiulinfan/bleach-vs-naruto-pocket
  (`51ee1e6923a671d9977ba60f8ea1db8d0b7eaa7d`)
- Engine: https://github.com/qiulinfan/pocket2d
  (`4d5fd6254c0ac8e7b5aef0b6a604cbd3b0132db1`, patch in `ios-port/`)
- Assets: the three pinned 5DPLAY submodules from `.gitmodules`
  (TagAssets / BleachVsNaruto / FlashSrc) — converted locally by the repo's
  own `tools/convert_*.py` with FFDec; no self-drawn replacements.

## What's in this tree (add to your fork of bleach-vs-naruto-pocket)

```
ios-port/            Pocket2D engine patch + base commit + explanation
ios/                 Native iOS app (UIKit host, touch overlay, XcodeGen project)
scripts/ios/         setup / convert / validate / build / package / validate scripts
.github/workflows/   build-ios.yml — the whole pipeline on macos-14
docs/                ios-audit.md, ios-checklist.md, ios-sideload.md
```

Copy these paths into the root of your fork (they do not collide with the
existing game tree), push to GitHub, then either push to `main` or press
**Run workflow**. The runner then does everything:

1. Checkout + recursive submodules (pinned SHAs).
2. Install CMake/Ninja/XcodeGen/Java/FFDec (26.2.1, pinned)/Python venv.
3. Convert the **full** roster: `convert_bvn.py --missing --jobs N` →
   `convert_maps.py` → `convert_effects.py` → `convert_ui.py` →
   `convert_musou_ui.py` (README order; musou after maps). Failures abort
   with logs.
4. Validate converted assets (counts of Lua scripts, frames, audio, UI,
   MUSOU, font) → `asset_conversion_report.json`.
5. Build Pocket2D + SDL3/SDL_image/SDL_ttf/SDL_mixer + Box2D 3 + Lua for
   **iOS arm64 static** with the added `ios-arm64` toolchain (editor/imgui
   excluded; desktop builds untouched).
6. Build the iOS app (landscape-only, fullscreen, status bar hidden), embed
   `project/` + `.engine/system` + original game icon into the IPA.
7. Package `BleachVsNarutoPocket.ipa` (unsigned by default; **signed
   automatically** when the `IOS_*` secrets exist — see docs/ios-sideload.md).
8. Validate the IPA (arm64, iOS platform, no macOS linkage, Info.plist,
   embedded resources) → `ipa_validation_report.json`, plus build info with
   commit + submodule SHAs.
9. Upload artifacts: **`BleachVsNarutoPocket-iOS-IPA`** and
   `BleachVsNarutoPocket-iOS-build-logs`.

## Gameplay is untouched

Touch input only synthesizes the exact SDL key events of the original player-1
bindings (`actions.json`: A/D/W/S, J/K/L/U/I/O) through the engine's own
event queue — every combo (S+J, W+J, U/S+U/W+U, I/W+I/S+I, J+K wankai,
direction throws, ghost steps), Lua script, character, animation, effect,
map, audio, UI and offline mode runs exactly as upstream. Multi-touch is
per-finger with slide/hold handling and stuck-input protection
(backgrounding, cancellation, rotation). Desktop keyboard input is unaffected.

## Honest status

The pipeline, patch and app source are complete in this repository tree. The
iOS build itself **has not been executed yet** (no macOS/Xcode in the
environment where this port was authored) — the first green run of the
workflow on GitHub Actions is the verification step, and any failure there
must be fixed at root cause in the scripts/patch, not skipped. **60 FPS on
iPhone XS Max is a target, not a measured result**: benchmark with the
engine's FPS overlay on device before claiming it (see docs/ios-checklist.md).

See `docs/ios-audit.md` (full source audit), `docs/ios-checklist.md`
(validation checklist) and `docs/ios-sideload.md` (download + install guide).