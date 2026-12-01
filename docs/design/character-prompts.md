# Bonk fox generation prompts

Generated with the built-in ImageGen workflow. The user-supplied image was used only as a mood, energy, silhouette and color reference—not as an edit target.

## Original character model sheet

```text
Use case: stylized-concept
Asset type: original macOS mascot character design sheet
Primary request: Design an original character for the Bonk input-guard app, using the reference only as inspiration for energetic anime expressiveness, oversized fox ears, warm orange-and-cream colors, fluffy silhouette, confident martial-arts attitude, and clear cel-animation readability. Do not reproduce or remix the depicted characters.
Subject: a small, original orange fox guardian named Bonk with one oversized fluffy tail, cream muzzle/chest/tail tip, bold dark-brown ear tips, expressive oval eyes, a spiky forehead tuft, compact athletic proportions, oversized paws, and a mischievous protective grin. Give the fox a distinctive deep-indigo sleeveless wrap vest, short coral sash, teal wrist guards, and a compact red rubber bonk mallet. No footwear-heavy costume; prioritize a strong readable silhouette at 100px tall.
Style/medium: polished 2D cel-animation character design, bold clean dark outlines, controlled flat shading, premium modern mascot art, expressive but not childish.
Composition/framing: square model sheet on a clean warm off-white background; one large centered three-quarter hero pose plus four small expression/pose callouts showing alert gaze, pounce, annoyed arms-crossed, and mallet bonk. Keep every pose fully visible and separated.
Color palette: burnt orange fur, warm cream accents, deep indigo clothing, coral-red sash and mallet, small teal details.
Constraints: wholly original design; exactly one tail; no text; no letters; no logos; no symbols; no franchise insignia; no copied costume; no watermark; no background scene; consistent character identity across all poses.
Avoid: yellow twin-tailed fox, exact facial proportions from the reference, orange martial-arts gi, blue undershirt-and-belt combination, anime franchise marks, photorealism, 3D rendering.
```

## Production sprite atlas

```text
Use case: stylized-concept
Asset type: production 4-by-4 game character sprite atlas for a macOS mascot
Primary request: Create a clean 4 columns by 4 rows sprite atlas of the exact original Bonk fox from the model sheet, preserving the same one-tailed identity, orange-and-cream fur, huge dark-tipped ears, deep-indigo sleeveless wrap vest, coral sash, teal wrist guards, and red rubber mallet.
Scene/backdrop: genuinely transparent background.
Style/medium: polished 2D cel-animation production sprites, bold clean dark outlines, controlled flat shading, consistent line weight and color.
Composition/framing: exactly sixteen equal invisible cells in a precise 4x4 grid, read left-to-right then top-to-bottom. Every sprite is a single full-body character, centered independently in its cell, consistent scale and baseline, generous transparent padding, no overlap across cells, no cropping.
Subject poses in exact row-major order: sleepy guarded idle; startled wake-up; alert cursor-tracking lean; low stalking crouch; airborne pounce; overhead mallet bonk; extended-paw swat; rapid double-handed mallet bonk; arms-crossed annoyed; covering both ears; dramatic angry stance; holding a plain red prohibition sign; claws-down clinging/bracing; sideways mid-tumble; pointing clearly upward; joyful victory celebration.
Constraints: exact 4x4 layout; transparent background; one character per cell; exactly one tail on every fox; consistent character identity; no text; no labels; no letters; no numbers; no logos; no symbols on clothing; no grid lines; no background scene; no watermark.
Avoid: character redesign, inconsistent costume or fur markings, extra tails, missing mallet where specified, cropped ears or tail, poses touching adjacent cells, photorealism, 3D rendering.
```

## Fox-face brand mark

```text
Use case: logo-brand
Asset type: master fox-face brand mark for a macOS menu-bar app, About window, documentation, and small UI placements
Input images: the Bonk concept sheet is the authoritative character reference
Primary request: Create a clean standalone head-and-upper-neck logo of the Bonk fox, preserving the oversized dark-brown-tipped ears, burnt-orange fur, warm cream inner ears and broad cream cheek/muzzle shape, spiky forehead tuft, large expressive dark oval eyes, small dark nose, and confident friendly smile.
Style/medium: polished flat vector-like cel-animation logo mark with bold smooth dark outlines and restrained shading
Composition/framing: centered near-front three-quarter face, ears fully visible, compact silhouette, transparent padding, readable at 18 pixels
Constraints: genuinely transparent background; one fox face only; no text; no badge; no mallet; no paws; no tail; no watermark
```

## macOS app icon

```text
Use case: logo-brand
Asset type: production macOS application icon master
Input images: the approved Bonk fox-face mark is the authoritative identity reference
Primary request: Place the same Bonk fox face prominently inside a polished deep-indigo rounded-square app-icon composition with a warm coral inner accent.
Style/medium: premium flat cel-animation app icon, bold clean outlines, restrained depth, crisp at small sizes
Composition/framing: centered head fills roughly 72 percent of the icon; balanced padding around ear tips
Constraints: preserve the face identity; no text; no mallet; no body; no tail; no symbols; transparent pixels outside the rounded-square icon; no watermark
```

## Agents-screen whale (2026-12-02)

The agents away-screen whale is two RGBA layers on one 1695×524 canvas: `Sources/BonkCore/Resources/bonk-whale-body.png` (the whale without its near flipper) and `bonk-whale-fin.png` (only the near flipper, its interior filled opaque black so it hides the body behind it). The app draws the whale 440 points wide, so 3.85 pixels per point, bends the body in code and rotates the flipper about its root at pixel (1147, 205). It was chosen from ten designs rendered on the real away-screen. Codex produced the art with its built-in image generation tool, requesting `gpt-6-astra`; the tool does not report the backend model it used.

### Whale

Two candidates were generated with `transparent_background=true` and no reference image; the second was kept. The native output was 1774×887 pixels. Processing: alpha values at or below 16 were cleared and the rest remapped from 16-255 to 0-255; a few off-palette pixels at alpha 32 or below were removed; the image was cropped to its alpha bounds with a 32-pixel transparent margin. Nothing was resized, traced or drawn.

```text
A precise clean ORIGINAL vector-style LINE ILLUSTRATION of one gentle baleen whale in full side profile, facing right. Entire whale with the head on the right and the tail on the left. Long calm gliding silhouette, one relaxed long flipper visible below, the far flipper subtly indicated, level horizontal tail flukes, tiny quiet eye. Fine parallel throat grooves under the head and a few isolated tiny barnacle dots. Anatomically graceful, not a cartoon, not a mascot.

The rendering is ONLY sharp smooth narrow solid-white and #7c8cff indigo strokes. Bright white outer contour; indigo interior throat lines; tiny near-white eye and barnacle dots. Restrained line density, no hatching or shading. Transparent blank spaces INSIDE the body and OUTSIDE the body. Absolutely no glow, no halo, no blur, no bloom, no feathering, no soft lighting, no fog, no clouds, no paint, no texture, no gradients, no filled-in body. Light-on-black style will come from the app, so render ONLY the crisp lines themselves.

Native high-definition output: 3072 pixels wide by 1536 pixels tall if supported, otherwise largest native landscape output possible. Do not upscale. Transparent RGBA PNG with clear empty alpha across the canvas apart from the linework. Whale fills 85% of the width, not cropped, leave margins around the entire silhouette and flippers. No black background, no white background, no checkerboard background, no scene, no extra objects, no text, logos, marks or watermark. Palette only WHITE and INDIGO #7c8cff.
```

### Layers

The near flipper covered part of the belly contour and throat grooves. That patch was repainted by the image model and composited back; every other pixel is the original.

1. Crop the original at (800, 12, 512, 512), mask out the near flipper, and save it as the edit target.
2. Generate the repair with the edit target as the reference image and `transparent_background=true` (native 1254×1254; the second of two candidates was kept).
3. Downsample the repair to the 512-pixel crop with premultiplied alpha, correct line endpoints by at most 3 pixels, and match the original stroke width and colour.
4. Composite the repair into the body only inside the flipper's footprint. Changed pixels outside that region: 0.
5. Extract the flipper from the original pixels (its white rim, tip dots and exact contour) and fill its interior with opaque black.
6. Verify: the fin drawn over the body, on black, matches the original whale on black with 0 differing pixels.

```text
Image 1 is a square transparent line-art image with a narrow diagonal missing patch through the lower throat/belly lines. This is the exact edit target. Fill ONLY that missing diagonal patch. Do not invent, replace or redraw any existing lines outside it.
Continue the existing indigo lines smoothly across the gap by joining corresponding visible ends. The existing line count and spacing on both sides must stay exactly the same. One additional short groove on the right may begin naturally within the repaired gap; do NOT create two extra grooves or any crossing lines. Continue the lower white belly contour smoothly across its gap at about 62% of image height. Preserve the thin smooth near-white and #7c8cff indigo line weights exactly.
The short small outlined shape hanging below the belly on the right is the far flipper: leave it exactly as it is. DO NOT add a large foreground flipper. Leave the upper horizontal white back contour and partial eye at the far right exactly where they are. Background and body interior transparent. No fills, shadows, glow, halo, blur or texture. Keep all existing line locations and the exact SQUARE crop registration. Return a high-definition native square PNG, at least 1024x1024, same composition. This is an inpainting repair, not a redesign.
```
