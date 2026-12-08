# 0.6.42 local validation

Validation date: 2026-12-08. Local version 0.6.42 / build 61; not a new release. The corrected external Pro review and its 100-case plan were used to prioritize recording fixes. A static finding, a passing check and a complete desktop case are recorded separately.

## Implemented fixes

- Each recording owns a backend, output, completion and session ID. Old or duplicate delegate events cannot finish a later recording.
- Startup failures attempt bounded cleanup. Stop/output validation has a 15-second deadline, with up to 5 seconds of recovery. If stopping cannot be confirmed, new recordings are blocked until restart.
- Save success requires a nonempty file, positive finite duration, a video track and a decodable first frame. This runtime guard is not a full-file corruption scan.
- Screenshot child processes have a 15-second deadline, termination escalation and one completion/temporary-file cleanup path. Both ordinary screenshots and scrolling frames use it.
- Reopening while a screenshot is pending keeps the capture bar hidden. Screenshot clipboard-write failure reports an error and restores the UI; the old pasteboard can already have been cleared.
- Lock contention is distinguished from lock creation/system errors; actual errors are displayed.
- Scrolling permission is checked again after requesting access. Initial frames obey dimension/pixel limits. Controls use WindowServer bounds, stay outside the capture area and are hidden before screen reads, including after Dock/reopen.

## Reproduce automated checks

Run on an Apple Silicon Mac with an interactive desktop and the required access for Vision:

```sh
./build.sh
LIGHTCAPTURE_TEST_OUTPUT=/tmp/lightcapture-selftest.png "./轻截 LightCapture.app/Contents/MacOS/LightCapture" --self-test --test-exit
"./轻截 LightCapture.app/Contents/MacOS/LightCapture" --reliability-tests
```

The final production code passed 57 self-test checks and 16 reliability groups. The latter use fake recording backends for failure/callback injection and real child processes for lock/process tests. They do not reproduce every ScreenCaptureKit failure. Synthetic permission tests do not grant or reset TCC permissions. Clipboard assertions use isolated pasteboards.

## Native recording checks

The explicit `--recording-smoke` entry records a generated test window for about five seconds in each audio mode and writes MP4/JSON to `/tmp/LightCapture-recording-smoke` (override with `LIGHTCAPTURE_RECORDING_TEST_DIR`). Microphone modes capture real microphone input and require informed local authorization. Do not run them unattended. To validate system audio, use an independent generated sound source; the application intentionally excludes its own process audio. `LIGHTCAPTURE_TEST_WINDOW_TITLE` is an explicit test-only override for selecting that fixture.

Four sequential native recordings completed. All four files fully decoded; video decoding timestamps and decoded presentation timestamps increased correctly. None mode had no audio track; the other modes had one audio track on macOS 27.2.1. Independent 440 Hz test audio was measured in system and both mode. The microphone sample had RMS zero: speech capture and simultaneous two-source audio/synchronization remain unaccepted. A track's presence is not evidence of audible microphone content. The initial five-second smoke files alone did not satisfy the sixty-second case. The extended native run subsequently recorded a generated timecode window for 63.205 seconds with no audio track and full-file decoding verified.

## Desktop checks and limitations

After refreshing only LightCapture's existing Device Control and Screen Recording registrations and following the system restart prompt, real scrolling captured a 1873 × 5024 test image. START, all 24 sections in order and END were confirmed by visual inspection and tiled OCR. The earlier control-panel contamination was absent in the final image. Clipboard import, editor save and editable rectangle copy/paste/undo were also exercised with generated test images.

Settings toggles and command-line permission diagnostics alone did not prove GUI access: the independently launched app initially still failed. Only the subsequent actual capture establishes access for this local installation.

The Pro plan has 100 cases. Current ledger: **53 PASS, 39 NOT RUN (including partial coverage), 0 FAIL, 8 BLOCKED**. Do not equate assertion counts with complete Pro cases. Raw recordings, screenshots and permission evidence remain outside the repository.

Extended acceptance verified independent 1 kHz system audio in a 5.068-second recording, a real installed-app menu stop producing 12.917 seconds of decodable video, an unwritable directory, an isolated 32 MB HFS+ volume filled to ENOSPC, and successful recordings after both failures. The temporary full volume was detached. Terminating the generated external recording target produced a native failure callback in about 0.108 seconds, before manual stop, and returned to idle. Dock reopening was not accepted: the UI tool timed out; the menu branch was verified.

The user's physical activation enabled A/B and floating-window screenshot checks: correct ALPHA/BRAVO images at 650 × 462 and floating target at 400 × 254. WIN-03 initially failed because native alerts can use an unnamed compositor surface larger than their AX bounds. Fixture-owned metadata established the shared centre and symmetric transparent margins. A dialog-only, unique same-process padded-surface fallback now handles this; exact matching retains priority and named-parent, wrong-PID, shifted and ambiguous candidates are rejected. After refreshing this build's existing screen/device-control registrations and restarting, the installed app captured the actual modal target (410 × 369), saved through the native panel. The earlier parent-window result before permission refresh was excluded. The fix passed the full 57-check self-test and 16 reliability groups; other OS compositor variants have not been accepted.

Native PNG/JPEG/PDF Save panels and reopen were checked with a marked 1920 × 1080 image. Signed fractional and cardinal rotations, annotation restoration by undo/redo, exact pixels after Cancel, and three fullscreen-preview exit methods were exercised. A populated 10000 × 5999 source rotated successfully; the whole extended-unit process peaked at 1,301,037,056 bytes. This is not an isolated rotation benchmark. Five ordinary app launches left the original unique process running; sixteen lock-probe competitors and SIGKILL/reacquire were also checked.

Remaining acceptance includes controlled microphone speech and dual-source sync (user deferred), older macOS and multiple displays (unavailable), complete real keyboard/IME/focus cases, native GUI upgrade/concurrent/reopen matrices, live early Finish/Cancel and fixed/dynamic/repeating scrolling pages. The tool repeatedly could not reach transient/non-key controls before scrolling auto-completed; auto-completion is not a substitute for early Finish/Cancel. Cross-app copy/import worked but an inconsistent pixel baseline prevents claiming exact preservation. No complete-plan or release acceptance is implied.

## Extended reproducible tests

```sh
zsh Tests/run-extended.sh --extended-units
zsh Tests/run-extended.sh --extended-app
python3 Tests/test-lock-processes.py /path/to/LightCaptureValidation
zsh Tests/build-recording-fixture.sh
```

These compile a separate test executable with assertions enabled and no installation/TCC identity changes. Unit checks cover malformed annotations, paste/edit stress, real canvas/scroll limits and large-image rotation. App checks execute the real capture recovery path with controlled child programs and a test error reporter, rather than displaying every native alert. The generated recording fixture is an independent app and plays a 1 kHz tone only when explicitly launched.

For native recording use `--extended-recording` with `LIGHTCAPTURE_EXTENDED_OUTPUT` and `LIGHTCAPTURE_EXTENDED_SCENARIO=standard|system|targetclose|diskfull|none-short`. Standard records a timecode window for sixty seconds; system/targetclose require `LIGHTCAPTURE_EXTENDED_TARGET` matching an explicit generated external fixture. `LIGHTCAPTURE_CLOSE_FIXTURE=1` permits terminating only the whitelisted disposable fixture. `zsh Tests/run-diskfull-test.sh` creates and fills only its temporary test volume and detaches it on exit. Check the scripts before running; recording needs existing screen permissions, and these extended scenarios do not capture microphone input.

Use `python3 Tests/verify-media.py FILE...` for full decoding, metadata, decoded timestamps and objective tone measurements. Test harness failures (including a discarded NSPasteboard-subclass experiment), retained test NSWindows and incorrectly attributed own-process audio are excluded from product conclusions.
