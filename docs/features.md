# Features and character behavior

Bonk keeps the desktop visible and the Mac awake while blocking unwanted keyboard, mouse, and trackpad input. It is useful for dashboards, demos, long-running tasks, keyboard cleaning, curious pets, and any moment when the screen should stay on but hands should stay off.

Bonk is not a replacement for the macOS Lock Screen. Anything already visible remains visible. Bonk is early-stage software; review the code and understand its Accessibility permission before relying on it.

## Highlights

- Native SwiftUI and AppKit menu-bar app with no game engine or web runtime
- Accessibility-backed global input suppression with fail-open cleanup
- Transparent protection across every connected display
- Instant 120 Hz local virtual-cursor tracking, independent of network decisions
- Typing-speed energy that grows the fox up to a safe visual limit, then counts down smoothly
- On-device responses shaped by movement gestures and typing pace
- Four-second reading windows and a resting fox after 20 seconds of inactivity
- Optional Jev direction for reaction, tone, pacing, flourish, intensity, and dialogue selection
- More than 600 curated dialogue options with context filtering and anti-repetition
- Double Escape as the only guarded-input path to macOS owner authentication
- Two-second Jev quiet-period scheduling to avoid jitter during input bursts
- Strict schema, allowlist, confidence, freshness, and bounds validation around every Jev result
- Complete deterministic offline reaction engine
- Keychain storage for the optional Jev API key
- Reproducible character assets and screenshot tooling
- Five bonk modes: classic fox, screen-off, and an agents away-screen with a whale, jellyfish or a cat-and-mouse cartoon behind it
- Opt-in intrusion camera that photographs genuine failed unlock attempts
- Local process-name scan that lists the agents still running while you are away

## Bonk modes

Choose what Bonk shows while guarding in **Settings → Bonk mode**. The mode is fixed for a guard session; stop Bonk to change it. Input blocking and double-Escape owner unlock work identically in every mode.

- **Classic fox** — the original transparent overlay with the reacting fox; the desktop stays visible.
- **Screen off** — an opaque black cover on every display, so the Mac looks powered off. The fox, its sounds, and Jev stay idle.
- **Agents away-screen** — a minimal black screen showing a lock, an `AWAY` lockup, an "agents at work" pill, a live waveform, the clock, and a "back soon" line. It lists the processes that match your configured agent names, updating as they start and stop, so a passerby sees that work is in progress and you will be back. Set your name in Settings to make the line read "John will be back soon". Only the main display (the one with the menu bar) shows these details; every other display is an opaque black playground. A large, faint, glowing whale swims through the whole time.

The whale is one object swimming through the display arrangement in macOS System Settings, seen through each display like a window: it crosses from one display to the next at one steady height, inside the band the displays share, and passes faintly behind the details on the main display. It is a real 3D model drawn as glowing line art. Its body flexes as it swims and its flippers paddle. It is always there: it swims left to right across the arrangement, turns around in 3D near the outer edge, and swims back right to left, in an endless loop. It is drawn large, about 850 points long, yet stays inside the height every display shares, so it is whole wherever it crosses a seam. Now and then it breaches: it leaps (staying below the top edge), rolls onto its back and crashes down, and the splash lands on every display at the same moment. With Reduce Motion enabled, the whale and the splash are not shown, and the waveform stays still.

A display that sits fully above another, with no horizontal span of its own, never shows the whale, though it still gets the splash. When a display sits above a laptop and they share no height, the whale eases between them at a gentle slope and noses down and up as it goes. It stays near the top edge of the laptop, and it breaches only where its lane is almost level, so breaches are rare there.

- **Jellyfish** — the same details on the main display, over line-art jellyfish rising through every display: moon jellies, sea nettles and comb jellies, with a dim distant layer, faint light from above and sinking marine snow. About a quarter of them make their own green or blue light. They flash one at a time, away from the clock, with 6 to 12 seconds of dark water between flashes; a flash lights the water round it, tints the display and catches the edges of nearby jellyfish. The first surprise comes 25 to 40 seconds in, then one every 45 to 80 seconds, each of the five once a round and never twice in a row: the whale passes in the distance, a giant jellyfish rises, a school of fish darts across, a wave of light sweeps through, or one jellyfish releases a brood of tiny ones. When an agent leaves the running list, a new jellyfish blooms on the main display. With Reduce Motion enabled, the sea is still and there are no surprises.
- **Cat and mouse** — the same details on the main display, over an original cartoon on a floor along the bottom of every display: a guard cat in a peaked cap, a mouse with a cable tail that lives in a port in the wall, and a dog in a cage. Seven short scenes play back to back as a story, starting 3 seconds in: the dog and the mouse play ball through the bars until it lands on the cat, the cat knocks the caged dog out with the ball from across the floor, the mouse lets the dog out and it comes back from a fight in the cat's cap, the cat takes the cap back, the cat chases the mouse home and hits the wall, the cat pins the mouse by its cable and eats its cookie, and the dog's sneeze rolls the cat into the cookie jar. When an agent leaves the running list, a cookie floats down by parachute and the mouse fetches it. Displays in a row join end to end; a display above or below joins the row at its nearer end, so the characters walk across all of it. A display the floor crosses right to left is drawn mirrored. With Reduce Motion enabled, everyone is shown asleep.

## Intrusion camera

Enable **Settings → Intrusion camera** to photograph whoever fails to unlock the Mac while it is bonked. Bonk asks for camera access when you turn it on. It captures a single photo **only** on a genuine failed unlock (a wrong password or biometric) — never on a cancelled prompt or a successful unlock — and saves it to `~/Pictures/Bonk/`. When you unlock, the menu shows how many attempts were captured and reveals the folder. This works in every mode and never delays unlocking.

## Character reactions

![Bonk's sixteen reaction states](images/reaction-gallery.png)

Mouse movement, clicks, scrolling, typing, and shortcut attempts produce different poses and motion. The virtual cursor follows movement immediately. While a message is within its four-second reading window, the fox stays in place so the bubble remains readable. Clicks and keys change its pose immediately while text waits; movement and scrolling respect the current reaction window. After 20 seconds without input, the fox rests and hides its bubble; the next input wakes it. Faster typing charges the fox from `1.0×` up to `1.65×`; after typing stops, it eases back to normal over four seconds.

Input attempts never open Touch ID. To unlock, press `Esc` twice within 650 milliseconds; holding the key does not count.
