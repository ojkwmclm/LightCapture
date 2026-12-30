# LightCapture

A compact screenshot, annotation and recording utility written in Swift / AppKit for Apple Silicon Macs, with Chinese and English interfaces.

[简体中文](README.md) · [Download v0.6.29](https://github.com/ojkwmclm/LightCapture/releases/tag/v0.6.29)

## License

LightCapture is licensed under the [GNU General Public License version 3](LICENSE) only (`GPL-3.0-only`). Sparkle and other third-party components retain their own licenses. See [third-party notices](THIRD_PARTY_NOTICES.md).

## Features

- Floating capture bar with clipboard import, window/region/primary-display capture, recording and editor controls.
- Window capture immediately captures the focused window. For region capture, left-drag to capture; right-click or Escape cancels.
- Editable arrows, rectangles, ellipses, freehand strokes, highlights, text, step markers and opaque redaction. Move, resize, restyle, delete and undo/redo annotations.
- PNG/JPEG/PDF export, image copy, crop, zoom, pinned references, manual vertical image combination and local Chinese/English OCR.
- Region/window/display MP4 recording with system audio, microphone, both or neither. Reopen from the Dock to access Stop.
- Clipboard import and the editor Paste button are enabled only when a readable image is available.

## Requirements and installation

**Apple Silicon (arm64), macOS 15 or later.** Intel builds are not provided or verified.

Download `LightCapture-v0.6.29-macOS-arm64.zip` from [Releases](https://github.com/ojkwmclm/LightCapture/releases), extract it and move the app into Applications.

The app is ad-hoc signed and has not been Developer ID signed or notarized. macOS may warn that the developer cannot be verified. Screen Recording permission is required for capture/recording; microphone recording needs microphone permission. Updating an ad-hoc build may require re-registering its permission entry.

Select the recording target and MP4 destination before starting. The quick bar hides during recording; reopen from the Dock or use the menu bar to stop.

## Scrolling capture

Use the down-arrow button on the quick bar or Capture → Scrolling Capture in the editor. Scroll to the desired starting point and select the scrolling content, excluding fixed headers and scrollbars. The app scrolls down, removes matching overlaps, and copies the result to the clipboard. Finish early with Escape, Finish, or the menu-bar Scrolling Capture / Finish action. Cancel discards the capture.

Extend the selection to the bottom of the scrolling viewport. If it ends above that edge, content below the selection cannot be included once the page reaches its scroll limit.

Screen Recording and Accessibility access are required. Keep the target window still and visible. It may remain in the background; moving it or covering the scroll point stops capture. Keep the entire region visible: partial occlusions may appear in the screenshot. Uncertain alignment stops with the successfully stitched result preserved. Limits: 80 sections, 40000 pixels high, or 60 megapixels. Select at least 100 × 100 points within one display. Fixed headers, animation and repeated content can prevent alignment.

In local v0.6.34, successful region, window, full-screen and scrolling captures copy to the clipboard and show the quick capture bar, without a success prompt or opening the editor. Paste in the destination app with ⌘V, or import the image from the clipboard in LightCapture to annotate it.

Local v0.6.36 uses one ordinary instance per user and app identity. Reopening wakes the existing process and preserves an active capture or dialog; otherwise it shows the quick bar. Fully quit older instances before the first launch after updating.

When the image editor is the focused window, Command-V imports a clipboard image; Command-C copies the selected editable annotation, or the whole annotated image when no annotation is selected. Command-V pastes an annotation as another editable object, or imports a clipboard image. Command-A clears annotation selection and selects the whole image, so Command-C copies the complete image. Text fields retain standard text shortcuts. Empty canvases cannot be selected and non-image clipboard contents do not replace the canvas.

## Shortcuts

| Action | Shortcut |
| --- | --- |
| Open image | ⌘O |
| Import clipboard image | ⌥⌘V |
| Region screenshot | ⌥⌘2 |
| Primary-display screenshot | ⌥⌘3 |
| Window screenshot | ⌥⌘4 |
| Save image | ⌘S |
| Copy annotated image | ⇧⌘C |
| Undo / redo | ⌘Z / ⇧⌘Z |

Choose Language from the quick-bar gear menu or the app menu: System Default, 简体中文 or English. Changes apply immediately and are remembered, preserving the current image, annotations and edit history. The app name remains LightCapture. System file-browser sidebars and permission dialogs follow macOS language settings.

Hold **Control** and scroll the mouse wheel in the editor to zoom around the pointer (1%–400%). Without Control, the wheel scrolls normally.

The editor provides eight canvas handles at corners and edge midpoints. Drag inward to crop or outward to add opaque white space without rescaling image content. Dimensions appear during the drag; Escape or right click cancels. Each completed drag is one undoable edit; annotations are flattened, and undo restores editable annotations. Limits: 1–40000 pixels per side and 60 megapixels total.


Local v0.6.31: Rotate opens a before/after adjustment window with a live preview and alignment grid. Use the slider or numeric field (-360° to 360°, 0.1° steps); positive angles turn clockwise. Options include automatic crop, background colour and full-screen preview. Confirm applies one undoable edit; Cancel leaves the image unchanged.

## Build and self-test

Install Xcode Command Line Tools, then run:

```sh
chmod +x build.sh
./build.sh
```

The script generates the app in the repository directory for `arm64-apple-macos15.0` using AppKit, Vision, ScreenCaptureKit, AVFoundation and Carbon.

In a macOS desktop session:

```sh
LIGHTCAPTURE_TEST_OUTPUT=/tmp/lightcapture-selftest.png "./LightCapture.app/Contents/MacOS/LightCapture" --self-test --test-exit
```

Clipboard tests use an isolated named pasteboard and do not write to the system clipboard. Physical mouse behavior, permissions and recording audio need separate acceptance tests. See [validation scope](docs/VALIDATION.md).

## Limitations

This is a 0.x release. Editable project files, recording pause, webcam overlays and video editing are not implemented. Image combination retains overlaps. Exports and cropping flatten annotations; crop supports undo. Window capture directly captures the focused application window by ID, without a picker. Full-screen screenshots currently use the primary display.

LightCapture independently implements a compact workflow inspired by FastStone Capture. It is not affiliated with FastStone and contains no FastStone binaries, resources or decompiled artifacts.

## Reliability checks

Local v0.6.42 isolates recording sessions, rolls back failed starts and bounds stopping/cleanup. If the old stream cannot be confirmed stopped, a restart is required before another recording. Save success requires readable video with a decodable first frame.

Run `--reliability-tests` for isolated fault injection. The explicit `--recording-smoke` option creates a generated test window and records four five-second samples including the microphone; it checks media structure, not sound-source acceptance. The app excludes its own audio, so use an independent generated source for system-audio tests. See [validation boundaries](docs/TESTING-v0.6.42.md).

## Application updates

From 0.6.44, use Check for Updates… from the app or quick-bar gear menu. Update Settings supports launch/daily checking and optional automatic download/install on quit (off by default). Updates use signed feeds and archives; restarts are deferred during capture, recording, dialogs and while an editor image is present. Versions before 0.6.44 require one manual installation. Online updates require a published signed release and feed; see [update and release instructions](docs/UPDATES.md).
