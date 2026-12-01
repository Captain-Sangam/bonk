# Interaction design

Bonk protects a still-visible desktop without behaving like a conventional lock screen. The character is the primary interface: input attempts produce short, readable reactions while the underlying applications receive nothing.

## Activate

Choose **Bonk this Mac** from the menu-bar paw or use your shortcut (default `⇧⌘B`), changeable in Settings. Activation has no confirmation dialog. Bonk creates an overlay on every display for the selected mode, starts the keep-awake assertion, and then enables input interception.

## Bonk modes

Settings offers three modes, fixed for the duration of a guard session:

- **Classic fox** — transparent overlays with the reacting fox described below.
- **Screen off** — opaque black on every display, so the Mac looks powered off; the fox, sounds, and Jev stay idle.
- **Agents away-screen** — a minimal black screen on every display with a lock, an `AWAY` lockup, an "agents at work" pill, an animated waveform, the clock, and a "back soon" line. It lists the running processes that match the agent names configured in Settings. When a name is set in Settings, the line reads "<name> will be back soon". A glowing line-art runner crosses the bottom of the screen throughout the session.

Input blocking and the double-Escape unlock behave identically in every mode. System trackpad gestures (Spaces swipes, Mission Control, App Exposé, Launchpad, Show Desktop and Notification Centre) are blocked for the whole guarded session, including while the unlock sheet is showing. The optional intrusion camera also applies to every mode: on a genuine failed unlock it saves one photo to `~/Pictures/Bonk/`, and the menu reports captured attempts after you unlock.

The agents-screen runner follows the real macOS display arrangement from its left-most edge to its right-most edge at 400 points per second. At each horizontal position, it uses the bottom edge of the lowest display, 28 points above the edge and clear of the screen's text. It appears on both displays while crossing a seam, steps up or down between different bottom edges, and crosses gaps without being drawn. An external display that overhangs a lower laptop shows the runner on its exposed left and right spans; a display fully above another shows no runner. After leaving the right edge, the runner waits two seconds off-screen before the next lap. Its look matches the screen: thin indigo and white line art with the waveform's soft glow and a faint indigo ground glow. Reduce Motion hides the runner, as it pauses the waveform. Display changes preserve the session clock and the opaque away-screen; the runner may jump once to match the new arrangement.

## Guarded behavior

| Attempt | Character behavior | System behavior |
| --- | --- | --- |
| Gentle pointer movement | Wake, look, and follow | Movement is suppressed; the virtual cursor updates instantly while the fox trails expressively. |
| Fast movement | Stalk or pounce | Speed and dominant direction remain local/coarse. |
| Clicks | Bonk, swat, or repeat-bonk | Clicks never reach the underlying app. |
| Typing | Grow with typing pace; annoyed, cover ears, or angry | Non-repeat key rate drives a bounded local scale envelope; typed content is never retained or sent. |
| Shortcut | Raise a stop sign | The shortcut is suppressed like other guarded input. |
| Scroll | Cling or tumble | Scroll magnitude and direction drive the pose. |
| Persistent activity | Show the unlock hint | Activity alone never opens authentication. |

The virtual cursor and fox deliberately use different motion systems. The cursor maps directly to the latest local virtual position at up to 120 Hz and has no easing. The fox keeps spring movement, poses, and secondary animation. Its position and display hold during each four-second message reading window, while gaze and facing continue tracking. Movement and scrolling cannot change a reaction before its window ends; clicks and keys restart the pose immediately while their text waits. After 20 seconds without input the fox rests with no speech bubble, and the next input wakes it immediately.

Rendered examples: [a click pose with the previous message still visible](images/polish-click-reading-window.png) and [idle rest with no bubble](images/polish-idle-rest.png).

Typing charges the fox from `1.0×` to a maximum of `1.65×`. After 350 milliseconds of quiet, the character shrinks smoothly back to normal over four seconds. A new burst interrupts the countdown and builds from the current size. Holding one key does not add energy.

## Jev-directed next beats

The complete reaction engine works locally. With the optional Jev add-on enabled, once input has been quiet for two seconds, Jev directs the next character beat by choosing a reaction, personality tone, intensity, story pacing, visual flourish, and one context-relevant line from the curated catalogue. This turns a burst into a small progression—such as sleepy, alert, smug, then cooldown—instead of allowing network responses to fight active movement.

Jev also observes the minimum text display window and cannot replace a message while someone is reading it.

The Jev Director section in Settings makes the state concrete: waiting for input to settle, directing, applied, or local fallback. It also shows the latest bounded decision and the number of Jev calls in the guarded session.

## Unlock

The only guarded-input gesture that starts macOS authentication is two separate Escape key presses within 650 milliseconds.

```mermaid
sequenceDiagram
    participant Owner
    participant Input as InputInterceptor
    participant Guard as GuardController
    participant macOS as LocalAuthentication

    Owner->>Input: Escape
    Note over Input: remember first press locally
    Owner->>Input: Escape within 650 ms
    Input->>Guard: authentication gesture
    Guard->>macOS: request device-owner authentication
    macOS-->>Guard: success or failure
    alt success
        Guard->>Guard: celebrate and clean up
    else failure or cancellation
        Guard->>Guard: resume Guard Mode
    end
```

Holding Escape does not count because auto-repeat events are ignored. An intervening non-Escape key resets the sequence. Mouse movement, clicks, scrolling, ordinary typing, shortcuts, and reaction escalation cannot open the authentication prompt.

During authentication, the event tap passes ordinary input through (gestures stay blocked) and the overlay captures the desktop so macOS can accept Touch ID or its system-controlled fallback. Bonk never implements or stores an owner password.

## Settings feedback

The TypeSafe API key area shows one state at a time: the saved key, masked to its final four characters, with **Replace…** and **Remove**; or a single entry field with **Save** (and **Cancel** when replacing). The old key stays until a new one is saved. The full value stays in the macOS Keychain and is never displayed again.
