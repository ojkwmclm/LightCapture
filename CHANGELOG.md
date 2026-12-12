# Changelog

## v0.6.45 (local build)

- Fix ad-hoc update installation/relaunch by selecting Sparkle’s supported replacement fallback with an explicit empty additional-process allowlist; retain signed feed/archive verification.
- Read the About version from the installed bundle and validate update policy during release preparation.
- Accept ten real installer scenarios and the actual application’s deferred restart, cancellation, image preservation and successful new-process relaunch.

## v0.6.44 (local build)

- Add Sparkle-based manual checks and optional automatic download/install using signed GitHub-hosted feeds and release archives. Automatic checking defaults on; automatic downloading defaults off.
- Defer update restarts during capture/recording/dialogs and while the editor has an image; expose a manual resume action with a save/discard warning.
- Add pinned framework retrieval, Keychain-backed release signing, a non-publishing release preparation script and isolated updater integration fixtures.

## v0.6.43 (local build)

- Localize the language/system-default menu entries and image open/save/combine panel titles and action buttons; retain immediate language switching and saved preference.

- Use LightCapture as the application name in both languages, including bundle, Finder/Dock, menus, window titles, permission guidance and recording filenames. Keep the bundle identifier and preferences unchanged.

## v0.6.42 (local build)

- Isolate each recording session and delegate, roll back failed starts, ignore stale/duplicate callbacks, and bound start/stop/cleanup waits. An unconfirmed stop blocks another recording until restart.
- Validate the recorded video before announcing save success, and keep the interface out of recording state when startup has already failed.
- Recheck device-control permission after requesting it; distinguish lock errors from an existing instance; add bounded screenshot child-process cleanup and initial scrolling-frame size validation.
- Keep scrolling controls out of captured pixels after Dock/reopen, validate actual WindowServer bounds and hide controls while taking each frame.
- Match native modal alerts whose unnamed compositor surfaces include symmetric transparent margins, without relaxing ordinary-window matching.
- Keep the quick bar hidden when reopening during a pending screenshot; report clipboard-write failure and restore the interface.
- Add fault-injection and generated-window recording tests. Real microphone content, older macOS, multi-display and remaining GUI acceptance are reported separately.

## v0.6.41 (local build)

- Open System Settings directly to Device Control & Data Access (Accessibility on older systems) after dismissing the scrolling-capture permission reminder with OK.

## v0.6.40 (local build)

- Copy and paste selected annotations as editable objects in the focused editor, preserving style and offsetting pasted copies. Toolbar Copy/Paste follows the same context.
- Command-A selects the whole image and clears annotation selection; Command-C then copies the complete annotated image. Text input retains its standard shortcuts.

## v0.6.39 (local build)

- Capture the focused application window directly without opening the window picker. Use focused-window accessibility bounds when permission already exists, otherwise frontmost application window order.
- Capture the window by ID, ignore the capture bar, and preserve clipboard/quick-bar completion.

## v0.6.38 (local build)

- Allow Command-C to copy the entire annotated image whenever the editor is focused and contains an image, without requiring Select All. Text input retains standard copy behaviour.

## v0.6.37 (local build)

- Add focused-editor Command-V to import clipboard images and Command-A to select the whole image, then Command-C to copy the annotated image.
- Preserve standard text shortcuts when editing text and leave other windows/apps unaffected. Selection borders are excluded from export.

## v0.6.36 (local build)

- Run one ordinary instance per user and application identity using an OS file lock. Additional launches wake the existing process and exit before constructing UI or registering shortcuts.
- Reopening shows the quick bar while preserving an active selection, recording or modal dialog. Existing editor content is retained.
- Keep self-tests isolated from the normal instance lock; verify lock exclusion using a separate process.

## v0.6.35 (local build)

- Show a persistent region-selection overlay per display instead of one window spanning multiple displays. Keep prompts centred on each display and start focus on the pointer display.
- Preserve cross-display drag coordinates and right-click/Escape cancellation. Cancel safely on display reconfiguration and restore the prior capture surface.

## v0.6.34 (local build)

- Show the quick capture bar after a screenshot is copied. Keep the editor closed and omit the success prompt.

## v0.6.33 (local build)

- Copy successful region, window, full-screen and scrolling screenshots directly to the clipboard as PNG, without a success prompt or opening the editor.
- Keep the current editor image intact; use Paste or Clipboard Import to edit a capture.

## v0.6.32 (local build)

- Keep the scrolling-capture introduction above ordinary application windows, including while inactive; share the existing permission-reminder window policy.

## v0.6.31 (local build)

- Replace the basic rotation prompt with a side-by-side adjustment window: before/after preview, alignment grid, continuous angle slider, 0.1° numeric stepping, automatic crop, background colour, and full-screen preview.
- Support signed -360° to 360° angles; positive rotates clockwise. Preview changes apply only on confirmation; Cancel keeps the original.
- Automatically crop to a centred rectangle within the rotated source when enabled.

## v0.6.30 (local build)

- Add an editor Rotate command for integer angles 1–360°, clockwise or counterclockwise.
- Expand output bounds to keep the whole image, fill empty areas white, and support undo/redo. Rotation flattens annotations; undo restores them.
- Validate angles and enforce the 40000-pixel side / 60-megapixel output limits.

## v0.6.29 (2026-11-05)

- Publish canvas resize handles and the screenshot timestamp filename from v0.6.26–v0.6.27, plus the permission reminder improvements.
- Correct the scrolling permission reminder to use Device Control & Data Access, with Accessibility noted as the alternate name on some systems, in Chinese and English.

## v0.6.28 (local build)

- Keep the scrolling-capture Accessibility permission reminder above ordinary application windows, including when LightCapture is inactive, across Spaces and alongside full-screen apps.

## v0.6.27 (user accepted, 2026-10-30)

- Add eight canvas resize handles at image corners and edge midpoints. Drag inward to crop or outward to add opaque white space without scaling source pixels.
- Preview dimensions while dragging; Escape or right click cancels. A completed drag is one undoable edit, with annotations flattened as for cropping.
- Limit dimensions to 1–40000 pixels per side and 60 megapixels total.

## v0.6.26 (local build)

- Use `screenshot-yyyyMMdd-HHmmss.png` as the default image export filename in both languages.

## v0.6.25 (2026-10-25)

- Add Control + mouse-wheel zoom anchored to the pointer in the image editor (1%–400%).
- Preserve ordinary wheel scrolling and keep exported pixels, annotations and undo history unchanged.
- Add viewport margins during pointer zoom so the anchor stays fixed across fit-to-scroll transitions.

## v0.6.24 (2026-10-24)

- Publish automatic scrolling capture and saved quick-bar position from local v0.6.22–v0.6.23 builds.
- User confirmed acceptance of the installed v0.6.24 scrolling speed update.
- Reduce normal scroll settling delay from 750 ms to 220 ms and increase the scroll step from 45% to 62% of the selection (capped at 760 points).
- Back off to at least 600 ms when alignment is uncertain, then gradually recover normal pacing.
- Enable compiler optimization while retaining Debug assertions for self-test validation.
- Synthetic image matching benchmark: median 236.8 ms → 2.34 ms per alignment; this is not an end-to-end capture speed measurement.


## v0.6.23 (local build)

- Add automatic downward scrolling capture from a selected content region, with overlap registration and duplicate removal.
- Add Finish/Cancel controls, bottom detection, partial-result preservation and image-size limits.
- Add quick-bar, editor capture menu, file menu and status-menu entry points in Chinese and English.
- Keep the visible target in place without activating its app; stop when the target window moves, closes or is covered by another ordinary app window.


## v0.6.22 (local build)

- Save the quick capture toolbar position when moved and restore it on launch.
- Keep the toolbar visible when a display is disconnected or its layout changes.

## v0.6.21

Initial public release of the existing Mac app.

- Compact floating screenshot and recording toolbar.
- Left-button capture confirmation and right-button/Escape cancellation; fixes for real mouse click-through.
- Editable annotations, OCR, image export, pinned references and manual image combination.
- Recording scope, save destination and optional system/microphone audio.
- Chinese/English UI and contextual tooltips.
- Clipboard image import and editor Paste button beside Copy.
- Four-corner full-screen icon and revised quick-bar button order.
- Consistent editor icon layout with top padding and tighter icon-to-label spacing.
