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
| `OverlayManager` | Maintains one high-level window per display and renders the active bonk mode: transparent for the classic fox, opaque black with a running fox for Screen off, and the away-screen for agents. Owns the Screen off session start time and the `AgentMonitor` lifecycle. |
| `FoxRunPath` / `FoxRunView` | Compute the display arrangement's bottom spans and render each display's masked portion of the run from the session clock. |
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

## Screen off run

`OverlayManager.show()` records one session start time, keeps it through window rebuilds, and clears it in `hide()`. Each rebuild constructs a `FoxRunPath` from the same `NSScreen.screens` snapshot used for the windows. The path splits global frames at every left and right edge, assigns each interval to the covering display with the lowest `minY` (ties use the lower screen index), and merges adjacent intervals with the same owner. A display fully above another has no owned span and never shows the fox.

Position and run-frame selection are pure functions of elapsed time. The fox's 138-point frame travels at 200 points per second from one sprite-width before the left edge to the right edge, then pauses for two seconds. Its eight-frame cycle covers 100 points. Each `FoxRunView` uses a 30 Hz timeline and draws a fixed `.run` presentation through the existing `BonkCharacterView` only while it overlaps that display. A mask clips the fox to the display's spans, at its own bottom edge. Gaps have no owner. Reduce Motion creates no outer timeline and draws a `.sleeping` presentation at the first span instead.

The run uses `bonk-fox-run.png`, a 4×2 RGBA sheet with 320-pixel cells and a 12-pixel crop inset. `BonkBrandAssets.runFrames(from:)` validates and crops the sheet; the atlas caches those frames separately from classic sprites. Missing or invalid run art falls back to the static walk sprite. The resource loader uses an existing packaged bundle without invoking `Bundle.module` for a missing file. The window itself remains opaque black, and replacement windows still appear before old ones close. The run does not change input interception, authentication, reactions, or sounds.

## Packaging

Swift Package Manager builds the core library, menu-bar executable, checks, tests, and screenshot renderer. [`Scripts/build-app.sh`](../Scripts/build-app.sh) assembles an ad-hoc signed macOS application in `dist/Bonk.app` and embeds the BonkCore resource bundle under `Contents/Resources`. See [Packaging and installation](packaging.md) for toolchain requirements, verification, installation destinations, and signing details.
