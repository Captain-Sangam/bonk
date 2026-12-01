# Plan: the fox runs across the bottom in Screen off mode

## 1. Outcome

In Bonk's Screen off mode, the fox now runs left to right along the bottom of the display arrangement for the whole guard session. The arrangement comes from macOS System Settings > Displays, read from the global `NSScreen.frame` rectangles. At each horizontal position the fox runs on the bottom edge of the lowest display there. It starts off the left-most edge, finishes past the right-most edge, waits about 2 s off-screen and runs again. On side-by-side displays it crosses each display in turn, and a fox crossing a seam shows on both displays. The black cover, the guard and authentication do not change. The fox gets a real eight-frame run cycle, generated with Codex image generation and used only by the `.run` state, so classic mode looks the same.

The run is a pure function of time and display geometry. `OverlayManager` stores one start time per guard session, and each display's window works out by itself where the fox is and draws its own part. No object is shared between windows, and the change adds no new failure path. If the run art is missing, the fox falls back to today's static walk sprite. One consequence of following the real arrangement: a display that sits fully above another display never shows the fox, because no part of the arrangement's bottom edge belongs to it.

## 2. Current behaviour

Revision inspected: `bonk` at `main`, `0510907053f21ac41649abbcae5187fa4d4ea054`.

- `Sources/BonkCore/Models.swift:14-29`: `BonkMode` has `classic`, `screenOff` and `agents`. The docs describe Screen off as "an opaque black cover on every display".
- `Sources/BonkCore/OverlayManager.swift:29-46` (`show`): runs once per guard session, subscribes to `didChangeScreenParametersNotification` (line 41-45) and calls `rebuildWindows`. `hide()` is at line 52-59.
- `Sources/BonkCore/OverlayManager.swift:62-104` (`rebuildWindows`): builds one `BonkOverlayWindow` per `NSScreen.screens` entry, in array order. Index 0 is the primary display, not the left-most. For `.screenOff` the root view is `Color.black.ignoresSafeArea()` (line 87-88). New windows are built and ordered front before the old ones close (line 73-103).
- `Sources/BonkCore/OverlayManager.swift:107-146` (`BonkOverlayWindow`): the frame is `screen.frame` (line 116, 122). Opaque modes set `isOpaque` and `backgroundColor = .black` (line 123-124), independent of the SwiftUI content. `setCapturingInput(true)` drops the level to `.floating` during authentication (line 134-145).
- `Sources/BonkCore/GuardController.swift:61-83`: only `classic` starts the reaction pipeline. Screen off has no `CharacterEngine` activity, sounds or Jev.
- `Sources/BonkCore/BonkCharacterView.swift:4-40`: `BonkCharacterView(presentation:)` draws the fox in a 132×146 bottom-aligned frame with its own always-running 30 fps `TimelineView` (line 12). `elapsed` is measured from `presentation.reactionStartedAt` (line 13). The atlas lookup is at line 19. Sprite drawing is 138×138 (line 52) and flips when `facing < 0` (line 53). The gait bob applies to `.walk` and `.stalk` only (line 95). Other states, including `.sleeping`, have no stretch, rotation or offset (line 65, 80, 104). If the atlas is missing, it draws the procedural `BonkCatDrawing` (line 26-27), whose tail swings with time (line 487-489).
- `Sources/BonkCore/BonkCharacterView.swift:115-186` (`BonkFoxSpriteAtlas`, `@MainActor private`):
  - Loads `bonk-fox-spritesheet.png` from the packaged bundle or `Bundle.module` (line 123-139).
  - Crops a 4×4 grid with a 12 px inset (line 142-164) and caches by atlas index (line 120, 144).
  - `.walk` and `.run` share index 2 (line 170). That sprite faces right.
- No code path produces `CharacterState.run`. Its only use is line 170.
- `Sources/BonkCore/BonkBrandAssets.swift:13-26`: `loadImage(named:)` looks for the PNG in `Bundle.main.resourceURL/Bonk_BonkCore.bundle` and falls back to `Bundle.module`. The packaged app puts the bundle at `Contents/Resources/Bonk_BonkCore.bundle` (`Scripts/build-app.sh:39`). SwiftPM's generated `Bundle.module` accessor looks only at `Bundle.main.bundleURL/Bonk_BonkCore.bundle` (the `.app` root) and the build path, and calls `fatalError` when it finds neither. So a packaged app on another machine crashes if a requested PNG is missing from the bundle. Verified in `.build/arm64-apple-macosx/debug/BonkCore.build/DerivedSources/resource_bundle_accessor.swift`.
- `Package.swift:18-20`: `Sources/BonkCore/Resources` is processed, so a new PNG there is bundled with no packaging change.
- `Sources/BonkCore/AwayScreenView.swift:83,171`: the agents screen animates with `TimelineView(.animation(minimumInterval: 1/60, paused: reduceMotion))` on every display and honours `accessibilityReduceMotion`.
- `Checks/BonkChecks.swift:39-50`: the `BonkChecks` executable (`make check`, `Makefile:30-31`) runs `runChecks()` and `PolishChecks.run()` without full Xcode. Line 51 checks that `BonkBrandAssets.foxLogo` loads.
- `Tests/BonkCoreTests/GuardControllerTests.swift:225-228` checks only that Screen off suppresses reactions and records the mode.
- These docs say the fox stays idle in Screen off: `docs/features.md:33` and `docs/interaction-design.md:14`. `docs/architecture.md:36` describes `OverlayManager`. `docs/design/character-prompts.md` holds the prompts for all generated fox art.
- Tools on this Mac: ImageMagick at `/opt/homebrew/bin/magick`, Python with PIL 10.4.

## 3. Decisions

| # | Decision | Why | Strongest rejected alternative |
|---|---|---|---|
| 1 | **Real-geometry path (lower envelope).** Split the horizontal extent of all global `NSScreen.frame` rectangles at every display's left and right edge. Each interval belongs to the covering display with the lowest bottom edge (`minY`), with ties going to the lower screen index. An interval no display covers is a gap. Adjacent intervals with the same owner merge into that display's *spans*. | The user chose the real macOS arrangement over a synthetic strip. The fox always runs on the arrangement's bottom edge and leaves past its right-most edge. Side-by-side displays are each fully owned. | **Display sequence**: sort displays by `minX` and lay their widths end to end. Rejected because with a laptop centred below a wider external (external at x −560…2000, laptop at 0…1440), it runs the whole external and then jumps back left to the laptop, so the lap ends at x 1440, not the right-most edge at 2000. **Route rotation**: rotate which display wins each lap, with vertical connectors. Rejected: much more code, and the fox leaves the bottom edge. |
| 2 | Each display draws its part of the fox at its own bottom edge, masked to its own spans. At a seam between displays with different bottoms, the fox steps up or down. A display that owns no span never draws the fox. A gap is crossed at constant speed with nothing drawn. | Follows from decision 1. The mask matters only where a span ends mid-display, for example an external that overhangs a laptop below it. | A climb or hop animation at seams. Deferred: not requested. |
| 3 | **Stateless clock.** `OverlayManager.show()` stores one session start time. It survives `rebuildWindows` and is cleared in `hide()`. The fox's global x and its run frame are pure functions of `now − start` and the path. | Every window computes the same answer from the same clock, with no shared object. The two halves at a seam can differ by at most one timeline tick. | A session object with one 30 Hz driver that keeps travelled distance across rebuilds. Rejected: more state. After a real layout change, a one-time jump of the fox is acceptable. |
| 4 | **Rendering.** The Screen off root becomes black plus a proposed `FoxRunView`. The window's own opacity and black background stay as they are. The fox is drawn with the existing `BonkCharacterView` using a fixed `CharacterPresentation` (`state: .run`, `facing: 1`, `reactionStartedAt: start`). It sits at local x = global x − `frame.minX`, bottom-aligned with a small inset, and appears only while it overlaps one of the display's spans. | Reuses the existing drawing and its missing-asset fallback. Safety comes from the window, not the view. | A separate renderer that takes elapsed time from outside and has no inner timeline. Rejected: its only gain is in the Reduce Motion case with the bundled atlas missing (decision 9). |
| 5 | **Frame driver.** When Reduce Motion is off, each Screen off window wraps the fox in `TimelineView(.animation(minimumInterval: 1/30))`. The inner `BonkCharacterView` exists only while the fox overlaps that display. | The agents screen already runs this pattern at 60 Hz on every display (`AwayScreenView.swift:171`), and an empty body is cheap. | A custom `TimelineSchedule` that sleeps until the fox's next entry. Deferred: add it if energy use is measured to matter, and mark the choice with a `ponytail:` comment. |
| 6 | **Run art.** Eight right-facing frames in one transparent RGBA PNG, `Sources/BonkCore/Resources/bonk-fox-run.png` (proposed). It is 4 columns × 2 rows of 320×320 px cells (1280×640 px), read row-major. Each cell has at least 12 px of transparent margin. The fox matches the existing atlas walk sprite in body scale and foot baseline. Generate the frames one at a time as square transparent images from the same character reference and a ground guide. Regenerate any frame that does not match, then rescale and assemble with ImageMagick. | The generator does not reliably produce an exact grid, but per-frame generation plus assembly works. 320 px cells give about the same pixels per point as the atlas crop (about 289 px drawn at 138 pt). | Generating the grid directly, or an 8×1 strip. Rejected: the generator does not produce either reliably. |
| 7 | **Loading and fallback.** `BonkBrandAssets` exposes the run image as a public static loaded with `loadImage(named:)`. `loadImage` stops calling `Bundle.module` when the packaged `Bonk_BonkCore.bundle` directory exists, and returns nil instead. A proposed public pure function crops eight frames from a `CGImage` (4×2 grid, 12 px inset) and returns nil when the image is not 2:1 or too small for the inset. `BonkFoxSpriteAtlas` caches run frames under keys separate from atlas indices. For `.run` it returns the frame chosen by decision 8's function, or index 2 when the frames are nil. A missing atlas still falls back to `BonkCatDrawing`. | The decoration can never crash, end or weaken the guard. The cropper the checks test is the one that runs. | Leaving `loadImage` unchanged. Rejected: a missing run PNG would crash a packaged app (see Current behaviour). |
| 8 | **Motion constants**, all in one place: speed 200 pt/s on every display; foxWidth 138 pt (`BonkCharacterView.swift:52`); one eight-frame cycle per 100 pt (16 fps). The fox's left edge goes from leftmost `minX` − foxWidth to rightmost `maxX`. One lap takes (extent + foxWidth) / speed, plus a 2 s pause. The frame index comes from one public static function, `FoxRunPath.frameIndex(elapsed:)`, used by both the atlas and the checks. | A constant speed matches the user's loop decision. | A constant lap time. Rejected: the fox would run faster on wider setups. |
| 9 | **Reduce Motion.** No timeline is built and the fox does not run. A `.sleeping` fox sits at the bottom of the display that owns the left-most span, at the span's start. With the bundled atlas present the fox is fully still: the inner timeline ticks but draws the same image every time. | Follows the agents screen, which pauses motion. A frozen running pose reads as broken. | Passing a frozen elapsed time so the procedural fallback's tail stops swinging. Rejected: it matters only when the bundled atlas is missing, and classic mode already ignores Reduce Motion. |
| 10 | **Checks** live in the `BonkChecks` executable (proposed `Checks/FoxRunChecks.swift`, called from `BonkChecks.main`). Each step adds its own assertions. | They run with `make check` on machines without full Xcode, like `PolishChecks`. | XCTest. Rejected: needs full Xcode. |
| 11 | **Implementer.** Codex with `gpt-6-astra` implements every step, including the art. | The art needs image generation, and one implementer keeps the steps coherent. | Claude for the code plus a separate art pass. Rejected: the council has one implementer. |

## 4. Scope and acceptance criteria

**Delivered:** the run in Screen off mode, the run art and its prompts, the checks, the `loadImage` guard, and doc updates.

**Excluded:**
- classic and agents modes
- input reactions, sounds, dialogue and Jev in Screen off
- authentication, interception and the guard state machine
- a setting to turn the run off

**Acceptance criteria:**

1. In Screen off mode on one display, the fox enters from the left edge at the bottom. It runs to the right edge at 200 pt/s with a cycling eight-frame run, leaves, and re-enters about 2 s later, for the whole session.
2. With side-by-side displays, the fox crosses them from the left-most to the right-most in arrangement order, whichever display is primary. A fox straddling a seam shows on both displays, with the same frame within one tick.
3. With different bottom edges, the fox runs on each display's own bottom edge. With a laptop centred below a wider external, the fox runs:
   - along the external's bottom left of the laptop,
   - then along the laptop's bottom,
   - then along the external's bottom right of the laptop,
   - and leaves past the external's right edge.

   A display fully above another never shows the fox, and the run still works.
4. Plugging or unplugging a display during a session keeps every display covered in opaque black. The run continues from the same session start time.
5. With Reduce Motion on, a still, sleeping fox sits at the bottom-left of the path and nothing runs.
6. If `bonk-fox-run.png` is missing or malformed, Screen off still works and the fox runs with the static walk sprite. This holds in a packaged app too, with no crash.
7. Classic mode's walk and every other state look exactly as before.
8. Authentication, the double-Escape gesture and fail-open behave exactly as before in Screen off.
9. `make verify app` passes, and the new checks run in `make check`.

**Failure cases to handle:** an empty screen list, zero total extent, screens in any order including negative x, displays stacked vertically or overlapping in x, a gap in x, and missing, malformed or too-small run art. Build no others.

## 5. Implementation plan

### Step 1: the run path

- **Change.** Proposed `Sources/BonkCore/FoxRunPath.swift`, a public `Sendable` value built from `[CGRect]`: global frames in `NSScreen.screens` order. It computes:
  - each screen's spans by original index (decision 1)
  - the extent and the lap period
  - the fox's global x for an elapsed time, nil during the pause
  - for a screen, whether the fox overlaps its spans
  - the Reduce Motion resting point (decision 9)
  - the static `frameIndex(elapsed:)` (decision 8)

  Constants follow decision 8. Proposed `Checks/FoxRunChecks.swift`, called from `BonkChecks.main` (`Checks/BonkChecks.swift:39-50`), holds the assertions below.
- **Implements.** Decisions 1, 2, 3, 8, 10.
- **Invariant.** It works for any input: an empty or zero-extent layout gives no spans and a nil position, and the period is never zero. Failures end with no fox drawn.
- **Verified today.** No such type exists, and `NSScreen.screens` order is not spatial (`OverlayManager.swift:65,76`).
- **Depends on.** Nothing.
- **Check.** `make check`, asserting:
  - Frames given out of order with negative x give spans in left-to-right order, and the fox reaches the left-most display first.
  - External `(-560, 900, 2560, 1440)` above laptop `(0, 0, 1440, 900)`: the external owns `[-560, 0)` and `[1440, 2000)`, the laptop owns `[0, 1440)`, and the fox's left edge ends at x 2000.
  - Two equal-width displays stacked exactly: the upper one owns no span.
  - Side-by-side displays with different bottoms each own their full width, and a fox straddling the seam overlaps both.
  - A gap is crossed at 200 pt/s with no owner.
  - The period equals (extent + 138) / 200 + 2 s, and the position is nil in the last 2 s.
  - `frameIndex` advances one frame per 12.5 pt of travel and wraps at 8.
  - An empty layout is safe.

### Step 2: loading, cropping and the `.run` atlas branch

- **Change.**
  - In `BonkBrandAssets.loadImage(named:)`, return nil without touching `Bundle.module` when the packaged `Bonk_BonkCore.bundle` directory exists but the file does not.
  - Add a public static for `bonk-fox-run` and the public pure run-frame cropper (decision 7).
  - Give `BonkFoxSpriteAtlas` a lookup that takes elapsed time. For `.run`, it uses cached run frames (separate keys) and `FoxRunPath.frameIndex(elapsed:)`; it falls back to index 2.
  - The call site at `BonkCharacterView.swift:19` passes `elapsed`.
  - `.walk` stays at index 2.
- **Implements.** Decisions 7 and 8.
- **Invariant.** Classic visuals stay unchanged, and no lookup can crash. Failures end with the static walk sprite.
- **Verified today.** `.walk` and `.run` share index 2 (`BonkCharacterView.swift:170`). The cache is keyed by atlas index (line 120, 144). Nothing produces `.run`. `loadImage` can reach `Bundle.module` (`BonkBrandAssets.swift:21`).
- **Depends on.** Step 1.
- **Check.** `make check`, asserting:
  - For a synthetic 1280×640 image whose eight cells each have a distinct fill colour, the cropper returns eight frames in row-major order (each frame's centre pixel matches its cell's colour).
  - For a 1:1 image, and for a 2:1 image too small for the 12 px inset, it returns nil.
  - The existing logo and icon loads still pass.

### Step 3: Screen off view and wiring

- **Change.**
  - `OverlayManager` stores a session start time in `show()` and clears it in `hide()`.
  - `rebuildWindows` builds one `FoxRunPath` from the same `screens` snapshot it uses for the windows. It passes the path, the screen index, the screen frame and the start time to each Screen off window.
  - The `.screenOff` root (`OverlayManager.swift:87-88`) becomes `ZStack { Color.black.ignoresSafeArea(); FoxRunView(...) }`.
  - `FoxRunView` (proposed, beside `FoxRunPath`) reads `@Environment(\.accessibilityReduceMotion)`:
    - When it is on, it draws decision 9's still fox and no timeline.
    - When it is off, it draws decision 5's timeline with the fox per decision 4, masked to the screen's spans in local coordinates.
- **Implements.** Decisions 2, 3, 4, 5 and 9.
- **Invariant.** The window stays opaque black whatever the view does (`OverlayManager.swift:123-124`). New windows are still built before old ones close, and nothing new can throw. Failures end with a black screen and no fox.
- **Verified today.** See Current behaviour for `show`, `rebuildWindows` and `BonkOverlayWindow`.
- **Depends on.** Steps 1 and 2.
- **Check.**
  - `make validate`.
  - By eye, in Screen off with the fallback walk sprite: one display, and two displays if available, with Reduce Motion on and off.

### Step 4: run art

- **Change.**
  - Codex generates eight original, right-facing run-cycle frames of the existing Bonk fox per decision 6.
  - It assembles them into `Sources/BonkCore/Resources/bonk-fox-run.png`.
  - It appends the prompts and the exact ImageMagick commands to `docs/design/character-prompts.md`.
  - Add to `Checks/FoxRunChecks.swift`: the run image loads through `BonkBrandAssets`; its `CGImage` is 1280×640 *pixels* (not `NSImage` points, which change with the PNG's DPI) with an alpha channel; and the cropper returns eight frames from it.
- **Implements.** Decision 6 and the user's art decision.
- **Invariant.** The fox stays an original character: one tail, no text or marks (`docs/contributing.md`). If the asset is wrong, the fox falls back.
- **Verified today.** The existing prompts are in `docs/design/character-prompts.md`.
- **Depends on.** Step 2.
- **Check.**
  - `make check`.
  - By eye: the eight frames on black at 138 pt, at the same scale and baseline as the classic walk sprite.
  - Then the run itself in Screen off, confirming `.run` cycles the new frames and not the fallback.

### Step 5: docs

- **Change.** Update `docs/features.md:33`, `docs/interaction-design.md:14` and `docs/architecture.md:36` to describe the run, including that a display fully above another does not show it.
- **Implements.** The user's "always on" decision.
- **Check.** Read-through.

## 6. Testing strategy

| Criteria | How they are checked |
|---|---|
| 1-3, 6 | Step 1, 2 and 4 checks, via `make check` (verified target, `Makefile:30-31`). |
| 6, packaged app | Build with `make app`, temporarily remove `bonk-fox-run.png` from `dist/Bonk.app/Contents/Resources/Bonk_BonkCore.bundle`, and confirm the app launches into Screen off with the walk sprite. The app's signature breaks, so do this on a scratch copy only. |
| 7, 8 | The existing `make verify` suite, plus checks by hand: classic mode's walk looks unchanged, and in Screen off the double-Escape unlock, a failed attempt and a cancel behave as before. |
| 1-5 | By eye: Screen off with one display, two side-by-side displays, and a hot-plug, with Reduce Motion on and off. Take a screenshot for the PR (`CONTRIBUTING.md`). |
| 9 | `make verify app`. |

Full Xcode is needed only for `make verify`.

## 7. Constraints and open questions

- **Settled.** The run follows the real arrangement, so a display fully above another never shows the fox. Changing that later is a swap of decision 1 for the display sequence, contained in `FoxRunPath`.
- **Assumption.** macOS hardware mirroring presents one `NSScreen`.
- **Open, non-blocking.** Whether decision 5's per-window timeline is cheap enough. The deferred custom schedule is the upgrade.
- **Readiness.** All steps are ready. Step 4 needs an implementer with image generation, so implement with `--implementer codex with astra`.

## 8. For the implementer

Before starting, confirm that `main` still matches `0510907` in `OverlayManager.swift`, `BonkCharacterView.swift` and `BonkBrandAssets.swift`.

- **Order.** Work through steps 1 to 5 in order. End each step with its check and a commit.
- **Stop on drift.** Stop if `rebuildWindows`, the window's opacity handling or the atlas lookup differ from Current behaviour.
- **Your call.** Routine details are yours to settle: names, file placement beside `FoxRunPath`, the bottom inset, and how the mask is built.
- **Art.** If a generated frame breaks the character's identity (a second tail, text, a different costume), regenerate it; do not ship it.
- **Notes.** Record as-built notes in a dated "As built" section at the end of this document.

## 9. Verification status

- **Inspected.** `bonk` at `0510907`. Every file reference was checked against the code. The `Bundle.module` behaviour was checked in the generated accessor.
- **Agent checks.** Both debaters checked the lower-envelope path, the stateless clock and the reuse of `BonkCharacterView` in the first two rounds. The final round checked a display-sequence revision, which this plan rejects in decision 1.
- **Not checked by the agents.** These final fixes:
  - the `loadImage` guard
  - pixel-size and distinct-cell checks
  - the static `frameIndex`
  - the Reduce Motion branch with no timeline
  - the post-art visual check

  Each came from the debaters' own plan checks.
- **Not yet run.** No build or test has been run for this plan.

## As built (2026-12-02)

- Baseline confirmed: branch `main`, HEAD `0510907053f21ac41649abbcae5187fa4d4ea054`; `OverlayManager.swift`, `BonkCharacterView.swift`, and `BonkBrandAssets.swift` matched Current behaviour before edits. No source drift was found.
- Step 1 done (`47a82e1`): added the public `Sendable` lower-envelope path, motion constants, frame function, resting point, and executable geometry/timing checks; `make check` passed, including negative/out-of-order screens, overhangs, stacking, seams, ties, gaps, pause/wrap, empty and zero-extent layouts.
- Step 2 done (`2808960`): added safe bundle loading, the public run image and production cropper, separate run-frame cache, elapsed-time lookup, and walk fallback; `make check` passed, including distinct-colour row-major crops, invalid dimensions/inset, and existing logo/icon loading.
- Step 3 done (`d9294bc`): added the session clock and masked `FoxRunView`, keeping opaque-window handling and replacement ordering intact; `make validate` and `make verify` passed (56 XCTest cases). Scratch PNGs of the fallback run and sleeping branch were rendered and inspected.
- Step 4 done (`c536290`): generated all eight frames individually with built-in ImageGen, inspected their identity, assembled the final 1280×640 RGBA sheet with ImageMagick, and recorded exact prompts/commands in `docs/design/character-prompts.md`; `make check` and `make app` passed. Inspected all eight at 138 pixels on black beside classic walk, verified at least 12 transparent pixels on every cell edge, and inspected eight successive runtime renders using the new poses. No identity regeneration was needed.
- Step 5 done (`6e3dd88`): updated `docs/features.md`, `docs/interaction-design.md`, and `docs/architecture.md`, including fully stacked display behaviour; read-through and `git diff --check` passed. Final `make verify app` passed, including warnings-as-errors build, executable checks, all 56 XCTest cases, packaging, and strict signature verification.
- Assumptions: use an 8-point bottom inset, a SwiftUI `Path` mask of full-height span rectangles, and the existing 146-point character container centred on the 138-point sprite. Keep run frames in a separate immutable array. Empty/zero-area screen rectangles own no span; timing checks use floating-point tolerance where required.
- Loading detail: this installed Xcode builds resource bundles with `Contents/Resources` inside them. The guard therefore resolves PNGs through `Bundle(url:)` instead of appending the filename to the bundle directory; it still never calls `Bundle.module` when that directory exists. The classic atlas now uses the same guarded internal loader so its missing-asset procedural fallback is safe too. No settled decision changed.
- Art detail: ImageGen returned 1254×1254 canvases; a shared 26.5% scale and contact/flight baselines normalize them. Near-invisible alpha specks inflated a trim-only draft and clipped ears; that draft was discarded. Final bounds are measured with a 5% alpha threshold while retaining the original alpha inside each crop. Intermediate frames, guides, scripts, and previews stayed in `/private/tmp/bonk-fox-runner` or the built-in generator's output directory, outside the repository.
- Packaged fallback checked in a scratch copy of the app with a render harness substituted for its executable: both missing run PNG and wrong-aspect run PNG rendered the static walk sprite without crashing. The signed `dist/Bonk.app` was left intact and reverified. This checks resource lookup and rendering, not an interactive guarded launch.
- Manual verification left, not passed: live Screen off entry, full lap/pause and continuous animation on one display; two side-by-side displays and seams with different bottom edges; overhang/stacked arrangements; hot-plug black coverage and retained session clock; actual system Reduce Motion on/off; classic walk and other states by eye; double-Escape unlock, successful/failed/cancelled authentication and fail-open in a live session; launching a scratch packaged app into Screen off with missing run art; a screenshot from that live session for a PR. Scratch sleeping previews injected a local flag because the system Reduce Motion environment value is read-only; they do not verify the system setting.
- Environment notes: the first sandboxed Swift check could not write compiler caches; required commands passed with approved cache access. Full Xcode was available. An initial full-suite compilation reported pre-existing async `NSLock` warnings in `GuardControllerTests.swift`; the suite passed and that file was not changed. A first standalone preview lacked its resource bundle; copying the bundle beside the harness resolved it.
- Remaining implementation: none. Energy measurement and a sleeping timeline schedule remain deferred as planned (`ponytail:` comment). No branches were created or switched, nothing was pushed, and protected pre-existing uncommitted work was not edited or staged. Only this plan file is included from `.agents/`.
