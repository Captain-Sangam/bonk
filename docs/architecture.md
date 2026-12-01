# Architecture

Bonk is a native SwiftUI and AppKit menu-bar application. Jev is an optional creative director for the character engine, while the safety-critical path remains local and deterministic: input interception, owner authentication, cleanup, instant cursor presentation, and fallback reactions do not depend on network access.

## Component map

```mermaid
flowchart LR
    UI[Menu bar and settings] --> AppModel
    AppModel --> GuardController
    GuardController --> InputInterceptor
    GuardController --> OverlayManager
    GuardController --> AwakeManager
    GuardController --> AuthenticationManager
    InputInterceptor -->|sanitized signal| ReactionController
    InputInterceptor -->|exact local position| CursorPresentation
    InputInterceptor -->|double Escape only| GuardController
    ReactionController --> LocalReactionProvider
    ReactionController -->|after 2 seconds quiet| JevReactionProvider
    LocalReactionProvider --> CharacterEngine
    JevReactionProvider -->|validated multi-axis direction| CharacterEngine
    CursorPresentation --> OverlayManager
    CharacterEngine --> OverlayManager
```

| Component | Responsibility |
| --- | --- |
| `AppModel` | Composes services, starts the global shortcut, and exposes app state to SwiftUI. |
| `GuardController` | Owns the guarded-session lifecycle and guarantees cleanup. |
| `InputInterceptor` | Suppresses Quartz input, classifies attempts, tracks the virtual cursor, and recognizes double Escape locally. |
| `ReactionController` | Presents immediate local feedback, debounces activity for two seconds, and applies only the latest validated Jev direction. |
| `JevReactionProvider` | Asks Jev to direct reaction, tone, intensity, pacing, flourish, and dialogue in one typed request. |
| `JevDirectorMonitor` | Exposes waiting, directing, applied, and local-fallback status to Settings. |
| `CharacterEngine` | Converts directed plans, dialogue history, typing energy, and local motion into a renderable presentation. |
| `DialogueCatalog` | Provides 636 bounded lines and context-filtered Jev candidate lists. |
| `OverlayManager` | Maintains one high-level window per display and renders the active bonk mode: transparent for the classic fox, opaque black for screen-off, and for agents the away-screen on the main display and a black whale playground on the others. Owns the session start time and the `AgentMonitor` lifecycle. |
| `WhalePath` / `WhaleView` | Compute the whale's route over the display arrangement, its pose, breaches and splashes from the session clock, and render each display's part. |
| `AgentMonitor` | Scans running-process names against the configured list for the agents away-screen (off the main thread). |
| `IntrusionCamera` | On a genuine failed unlock, captures one photo to `~/Pictures/Bonk/`; off-main and fire-and-forget. |
| `AuthenticationManager` | Delegates owner verification to macOS `LocalAuthentication`, mapping the error so only a genuine rejection counts as a failed attempt. |
| `AwakeManager` | Holds the activity assertion used while Guard Mode is active. |

## Guard state machine

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> armed: activate
    armed --> reacting: attempted input
    reacting --> armed: reaction settles
    armed --> authenticating: double Escape
    reacting --> authenticating: double Escape
    authenticating --> idle: owner verified
    authenticating --> armed: cancelled or rejected
    armed --> idle: fail-open cleanup
    reacting --> idle: fail-open cleanup
    authenticating --> idle: unrecoverable failure
```

Activation creates every overlay before input interception begins. Shutdown and fail-open paths stop the event tap, release the power assertion, close overlays, and cancel pending reaction work.

## Input and rendering flow

The Quartz event-tap callback performs bounded local work and returns `nil` so events do not reach ordinary applications. Mouse deltas update a local virtual cursor at up to 120 Hz because the system cursor itself cannot move while events are suppressed.

Exact cursor position is published through a dedicated `CursorPresentation` and rendered without easing. The fox's body remains on its own spring-animated presentation path. `CharacterEngine` also owns the bounded typing-scale envelope and recent dialogue history.

The reaction snapshot receives only coarse direction, motion energy, typing pace, cursor region, event category, and aggregate counts. Each input resets a two-second Jev quiet-period task. A fresh result may affect character presentation but never the event tap, authentication, overlay lifecycle, or fail-open cleanup.

## Agents-screen whale

`OverlayManager.show()` records one session start time, keeps it through window rebuilds, and clears it in `hide()`. Each rebuild constructs a `WhalePath` from the same `NSScreen.screens` snapshot used for the windows, seeded from the session start. The path splits global frames at every left and right edge, assigns each interval to the covering display with the lowest `minY` (ties use the lower screen index), and merges adjacent intervals with the same owner. A display fully above another has no owned span and never shows the whale. Each window's root is an `AgentsDisplayView`: the full `AwayScreenView` on `NSScreen.screens.first`, the main display, and opaque black on the others, with that display's `WhaleView` on top. The window stays opaque black whatever the view draws.

Everything the whale does is a pure function of elapsed session time and the path, so every window draws its own part of the same swim with nothing shared. Each pass crosses the whole extent at 120 points per second, then pauses for 24 seconds; odd passes swim back the other way. The lane is about 400 points above the owning span's bottom edge, varied per pass and eased across seams with different bottoms. Breaches come from a seeded SplitMix64 schedule: a pass breaches with probability 0.4, centred on a seeded point between a quarter and three quarters of the way across, and only if the whole 4.4-second breach fits inside the pass. Its landing time and point give the splash, which every display draws at the same moment.

`WhaleView` uses a 60 Hz timeline, like the waveform, and builds a `Canvas` only while the whale overlaps that display or a splash is playing. The body is cut into 64 vertical strips. Each strip is sheared so that its left and right edges sit on a wave that runs from head to tail and grows toward the fluke, so neighbours meet exactly and every pixel is the original art. The near flipper is a separate layer with a black-filled interior that hides the body behind it; it rides the wave at its root and paddles. The whole whale is drawn into one layer, composited with `plusLighter` at partial opacity under a soft indigo shadow glow, so it adds light and never darkens the details. A breach lifts, pitches and rolls the layer (a vertical flip reads as the whale on its back). The spray is clipped to the display's spans; the droplets on the glass are drawn on every display. Reduce Motion builds no timeline and draws nothing.

The art is `bonk-whale-body.png` and `bonk-whale-fin.png`, two RGBA layers on one 1695×524 canvas, 3.85 pixels per drawn point at the 440-point width. Missing, mismatched or too-small layers give no whale. The resource loader uses an existing packaged bundle without invoking `Bundle.module` for a missing file. Replacement windows still appear before old ones close. Offscreen previews pin the animation clock through the `pinnedRenderDate` environment value. The whale does not change input interception, authentication, reactions, or sounds.

## Packaging

Swift Package Manager builds the core library, menu-bar executable, checks, tests, and screenshot renderer. [`Scripts/build-app.sh`](../Scripts/build-app.sh) assembles an ad-hoc signed macOS application in `dist/Bonk.app` and embeds the BonkCore resource bundle under `Contents/Resources`. See [Packaging and installation](packaging.md) for toolchain requirements, verification, installation destinations, and signing details.
