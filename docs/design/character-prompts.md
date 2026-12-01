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

## Screen off run cycle (2026-12-02)

Generated one frame per built-in ImageGen call, with transparency enabled. No CLI/API fallback was used. Every frame uses the existing atlas walk cell and a ground guide. Frames 2–8 also use frame 1 as an identity reference. All eight were inspected for one tail, the original face and costume, and no marks; no identity regeneration was needed.

The output is `Sources/BonkCore/Resources/bonk-fox-run.png`: RGBA, 1280×640 pixels, four columns and two rows of 320×320 cells, in the order below. Contact poses share the classic walk baseline; flight poses rise above it. All cells have at least 12 transparent pixels on every edge. The classic atlas is unchanged.

### Reference preparation

These commands ran from the repository root. All intermediate files stayed outside the repository in `/private/tmp/bonk-fox-runner`.

```sh
mkdir -p /private/tmp/bonk-fox-runner
/opt/homebrew/bin/magick Sources/BonkCore/Resources/bonk-fox-spritesheet.png -crop 314x314+627+0 +repage -resize 1024x1024 /private/tmp/bonk-fox-runner/walk-reference.png
/opt/homebrew/bin/magick -size 1024x1024 xc:none -stroke '#777777' -strokewidth 3 -draw 'line 64,900 960,900' -stroke '#bbbbbb' -strokewidth 2 -fill none -draw 'rectangle 64,64 960,960' /private/tmp/bonk-fox-runner/ground-guide.png
```

### Generation inputs

The exact prompts follow. Image 1 is `walk-reference.png`; image 2 is `ground-guide.png`; image 3, when specified, is `frame-1.png`. Copy each returned image to `frame-N.png` in the temporary directory. The generator returned 1254×1254 transparent canvases, despite the 1024×1024 prompt; the assembly explicitly normalizes them. Do not include guide marks in the result.

### Frame 1

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 1 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: running to the RIGHT, three-quarter side view matching the reference, slight forward body lean, near leg fully forward with heel contacting the ground at y=900, far leg stretched backward with toe just lifting. This is the first contact pose. Show both legs clearly. Tail arcs behind to the LEFT.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
```

### Frame 2

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 2 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Near-leg DOWN/compression immediately after frame 1 contact: planted near paw under the body's forward centre, near knee bent to absorb weight, body lowered slightly; far leg bent behind and beginning recovery. Keep the head facing right, do not change camera. Ground-contact paw at guide baseline. A clear compressed running stride, not standing.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose.
```

### Frame 3

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 3 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Near-leg PASSING/recoil: supporting near leg is nearly vertical under the hips, far thigh swings forward with knee lifted, far paw tucked under the body. Body rises from the down pose. Arms shift subtly but keep the same hand carrying the red mallet. This must differ clearly from contact and compression.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose.
```

### Frame 4

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 4 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Near-leg PUSH-OFF/flight: near leg extends backward from the hip and its toe has just left the ground, far knee drives forward and upward with paw bent underneath. Both feet are slightly airborne; body about 16 source pixels higher than contact. Show a clear running flight, no ground shadow.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose.
```

### Frame 5

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 5 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Opposite-leg CONTACT, halfway through the run cycle: far leg reaches forward and its heel meets the ground; near leg stretches backward, toe lifting. This is the opposite leg configuration to frame 1, NOT a mirrored fox. Fox still faces right and tail stays left. Keep the same face, body, mallet hand and camera.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose. The forward-reaching far leg should appear behind the near thigh at the hip and slightly darker orange; the near leg passes IN FRONT of the far thigh and stretches backward to the left.
```

### Frame 6

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 6 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Opposite-leg DOWN/compression: far paw planted under the body's forward centre, far knee bends to absorb weight, near leg folded behind and starting to recover; body slightly lowered. This is the counterpart to frame 2 with the legs exchanged, while fox, clothing, tail and mallet remain facing right.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose. The bent supporting far leg is behind the near thigh at the hip, slightly darker orange; the near leg passes IN FRONT of the far thigh and folds backward to the left.
```

### Frame 7

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 7 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Opposite-leg PASSING/recoil: far leg supports under the hips, near thigh swings forward with knee lifted and near paw tucked up; body rises. Counterpart to frame 3 with opposite legs leading. Preserve right-facing head, camera, costume, single tail, and same mallet hand.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose. The straight supporting far leg is behind the raised near thigh at the hip and slightly darker orange; the bright near thigh crosses IN FRONT, knee lifted forward, paw tucked under.
```

### Frame 8

```text
Use case: identity-preserve.
Asset type: one square transparent production animation frame, frame 8 of an eight-frame right-facing bipedal run cycle for the original Bonk fox.
Input image 1 is the authoritative existing Bonk walk-sprite identity reference. Input image 2 is a ground/composition guide only; omit every guide mark from the output.
Preserve the exact recognizable character: enormous dark-brown-tipped upright ears, orange fur, cream muzzle/chest/inner ears, large dark oval eyes, short spiky forehead tuft, deep-indigo sleeveless wrap vest, coral waist sash, teal wrist guards, oversized bare orange paws, exactly ONE fluffy orange tail with cream tip. Keep the compact proportions and clean dark outlines of the reference. Carry the same small red cylindrical rubber mallet low in the near hand, oriented horizontally in front; the other arm pumps beside the body.
Pose: Opposite-leg PUSH-OFF/flight, connecting back to frame 1: far leg extends backward and toe just lifts off, near knee drives forward and up, near paw ready to extend into frame 1 contact. Both feet slightly airborne, body about 16 source pixels higher than contact. Keep right-facing head, one tail left, same costume and mallet.
Composition: one complete character on a square 1024x1024 transparent canvas. Keep the head/body scale consistent with the reference; head near x=600 y=390, hips near x=520 y=690, ears above, paw ground contact at y=900. Leave at least 64 transparent pixels on all edges. Do not crop paws, ears, tail or mallet. No floor, shadow, guide, text, symbol or watermark. Smooth clean alpha edges, no colored fringe. Crisp flat cel animation, restrained shading, same original costume and facial identity; no redesign or extra tails.
Input image 3 is the approved first run frame: preserve its exact face, costume, rendering, head size, tail size, mallet and camera across the sequence. Change only the gait phase described above. Do not simply repeat its leg pose. The backward-extending far leg is behind the near thigh at the hip, slightly darker orange; the bright near thigh crosses IN FRONT and drives forward with the near knee up and paw tucked, preparing to reach forward into frame 1.
```

### Assembly and inspection commands

Use one shared 26.5% scale. The 5% alpha threshold is used only to measure the subject bounds and exclude near-invisible stray pixels outside it; the cropped subject retains its original alpha. This avoids resizing each pose to a different scale. Contact/passing cells end at y=306; flight cells end at y=286. Padding remains transparent. The first trim-only draft clipped ears because faint stray pixels inflated the bounds; it was discarded before the final sheet.

```sh
for frame in {1..8}; do
  height=307
  if [[ "$frame" == 4 || "$frame" == 8 ]]; then height=287; fi
  bounds=$(/opt/homebrew/bin/magick "/private/tmp/bonk-fox-runner/frame-$frame.png" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
  /opt/homebrew/bin/magick "/private/tmp/bonk-fox-runner/frame-$frame.png" -crop "$bounds" +repage -resize 26.5% -background none -gravity south -extent "320x$height" -gravity north -extent 320x320 "PNG32:/private/tmp/bonk-fox-runner/cell-$frame.png"
done
/opt/homebrew/bin/magick /private/tmp/bonk-fox-runner/cell-{1,2,3,4}.png +append /private/tmp/bonk-fox-runner/row-1.png
/opt/homebrew/bin/magick /private/tmp/bonk-fox-runner/cell-{5,6,7,8}.png +append /private/tmp/bonk-fox-runner/row-2.png
/opt/homebrew/bin/magick /private/tmp/bonk-fox-runner/row-{1,2}.png -append -strip PNG32:Sources/BonkCore/Resources/bonk-fox-run.png
/opt/homebrew/bin/magick identify Sources/BonkCore/Resources/bonk-fox-run.png
for frame in {1..8}; do
  /opt/homebrew/bin/magick "/private/tmp/bonk-fox-runner/cell-$frame.png" -crop 296x296+12+12 +repage -resize 138x138 -background black -alpha remove -alpha off "/private/tmp/bonk-fox-runner/preview-$frame.png"
done
/opt/homebrew/bin/magick Sources/BonkCore/Resources/bonk-fox-spritesheet.png -crop 290x290+639+12 +repage -resize 138x138 -background black -alpha remove -alpha off /private/tmp/bonk-fox-runner/classic-walk.png
/opt/homebrew/bin/magick montage /private/tmp/bonk-fox-runner/classic-walk.png /private/tmp/bonk-fox-runner/preview-{1,2,3,4,5,6,7,8}.png -tile 3x3 -geometry 138x138+12+12 -background black /private/tmp/bonk-fox-runner/size-comparison.png
```

The final sheet and the 138-pixel comparison on black were inspected: classic walk is the first tile, followed by the eight run poses. The full Screen off motion on physical displays remains a manual verification item in the implementation plan.
