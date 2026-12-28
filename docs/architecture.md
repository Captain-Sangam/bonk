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
| `OverlayManager` | Maintains one high-level window per display and renders the active bonk mode: transparent for the classic fox, opaque black for screen-off, and for agents the away-screen on the main display and a black whale playground on the others. Jellyfish and cat and mouse draw the same details over their own scene. Owns the session start time and the `AgentMonitor` lifecycle. |
| `WhalePath` / `WhaleView` / `WhaleModel` | Compute the whale's global path, pose, breaches and splashes from the session clock; render each display's part of a code-built 3D whale as line art. |
| `JellySea` / `JellySeaView` | Compute the jellyfish, their flashes and the surprises from the session clock and draw each display's part of the sea. `AgentFinishLog` records when agents leave the running list. |
| `ToonWorld` / `ToonLayout` / `ToonRoomView` | Lay one floor through the displays and play the cat-and-mouse story along it. |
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

`OverlayManager.show()` records one session start time, keeps it through window rebuilds, and clears it in `hide()`. Each rebuild constructs a `WhalePath` from the same `NSScreen.screens` snapshot used for the windows, seeded from the session start. Each window's root is an `AgentsDisplayView`: the full `AwayScreenView` on `NSScreen.screens.first`, the main display, and opaque black on the others, with that display's `WhaleView` on top. The window stays opaque black whatever the view draws.

The whale is one object in global screen coordinates (y up), about 850 points long. Everything it does is a pure function of elapsed session time and the path, with nothing per window: each window evaluates the same pose and draws the part that falls inside its own frame, through a camera that is that frame. It is always present: it fades in over two seconds and then swims a loop for the whole session, at 140 points per second, from a seeded start on a straight leg. The loop is a near leg, a semicircular turn into the screen inside the right-most edge, a far leg, and a turn back inside the left-most edge (turn radius up to 0.38 lengths, limits 0.36 lengths inside the edges), so the whale never leaves through an outer edge. The camera looks down by 0.24 radians, so the far leg sits higher and the back and flukes read. The path's lane is a single screen height inside the band shared by every display along the arrangement (the lower-envelope spans, which also record each owner's top and bottom): it leaves room below for the hanging flippers and the near leg, above for the back and the far leg, and above that for a breach, and drifts slowly within that band. When the displays share no band, per-display middles are eased over a ramp at least 560 points wide. The breach lift is whatever fits under the lowest top edge, up to a quarter of a length; with less than 0.08 lengths of room there are no breaches. Breaches come from a seeded SplitMix64 schedule of 45-second slots: a slot breaches with probability 0.5, at a seeded time whose whole 5-second breach stays on one straight leg. The breach lifts and pitches the whale and adds a full barrel roll; its landing gives the splash, which every display draws at the same moment.

`WhaleModel` is an original whale built in code: 72 elliptical sections lofted along the spine, whose side profile follows the picked design, plus flukes, a dorsal fin and two pectoral fins as plates. Every frame the spine bends along a wave that runs from head to tail and grows into the fluke stroke; the flippers paddle; then the mesh is rotated (roll, pitch, heading) and projected. Line weights stay fine at the larger size rather than scaling with it. Body chunks and plates are drawn back to front: each is filled black, which hides what is behind it, then its silhouette edges (faces turning between front and back), throat grooves, mouth line, eyes and barnacles are stroked. The drawing is replayed twice: a blurred indigo glow pass and a crisp pass, composited with `plusLighter` so the whale adds light and never darkens the details. `WhaleView` uses a 60 Hz timeline, like the waveform, and builds a `Canvas` only while the whale can fall inside that display or a splash is playing. `WhalePath.screenBounds` measures the drawn whale for the checks. The spray is drawn where it lands; the droplets on the glass are drawn on every display. Reduce Motion builds no timeline and draws nothing. Offscreen previews pin the animation clock through the `pinnedRenderDate` environment value. The whale does not change input interception, authentication, reactions, or sounds.

## Packaging

Swift Package Manager builds the core library, menu-bar executable, checks, tests, and screenshot renderer. [`Scripts/build-app.sh`](../Scripts/build-app.sh) assembles an ad-hoc signed macOS application in `dist/Bonk.app` and embeds the BonkCore resource bundle under `Contents/Resources`. See [Packaging and installation](packaging.md) for toolchain requirements, verification, installation destinations, and signing details.
