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

## Agents-screen runner (2026-12-02)

The agents away-screen runner is `Sources/BonkCore/Resources/bonk-runner.png`: an original little robot rover, an "agent at work", in the away-screen's palette. Codex with `gpt-6-astra` produced it, and it was chosen from ten options rendered on the real away-screen. It is RGBA, 2560×1280 pixels, four columns and two rows of 640×640 cells, read row-major. The app crops 12 pixels from each cell edge and draws the 616-pixel frame at 138 points, so on a Retina display each 276-pixel drawn frame comes from more than twice as many source pixels.

It is not image-model output. A deterministic Pillow script draws authored vector paths at 2560×2560 per frame and downsamples once with Lanczos to 640×640, so every frame is crisp and identical except for its motion. There are no external artwork or character references.

Frame rules: transparent background, right-facing, ground contact on y = 600, at least 28 transparent pixels on every edge, palette `#7c8cff`, white at partial alpha, and `#5bb79a` for the antenna light only, no outer halo (the app adds its own bloom). The eight frames are one wheel turn: eight fixed dim spokes per wheel, and one bright spoke and rim dot that advance 45° clockwise per frame. The rolling radius is 94.75 pixels, so `FoxRunPath.cycleDistance` is 133 points and the wheels do not skate.

### Design prompt

```text
Original tiny robot rover, right-facing: rounded asymmetric chassis, two large wheels with eight evenly spaced fixed dim spokes, one bright marker spoke and rim dot rotating clockwise 45 degrees per frame, slight body bob, one round sensor eye, a short antenna with one tiny #5bb79a light. Crisp #7c8cff and white line art, 4-6 px main strokes, transparent. Eight frames, seamless loop, y=600 ground, fixed scale, no text or logos, no broad halo.
```

### Command

Save the script below as `render_08_10.py`, create an empty `runner-tmp` folder beside it, and run it with Pillow 10.4. It writes `08-rover-agent/f1.png` … `f8.png` and the assembled `sheet.png`, and checks that phase 8 matches phase 0 byte for byte. Copy `sheet.png` to `Sources/BonkCore/Resources/bonk-runner.png`.

```sh
mkdir runner-tmp
python3 render_08_10.py --option 08
```

The same script draws two other runner options (`09`, a comet wisp, and `10`, a line hare), which are not shipped.

### Script

```python
#!/usr/bin/env python3
"""Original deterministic artwork for Bonk, options 08-10; Pillow only."""
from PIL import Image, ImageDraw, ImageChops, ImageFilter
from pathlib import Path
import math, argparse, json

OUT = Path('runner-art')  # any empty folder
TMP = Path('runner-tmp')  # any empty folder
S = 4
TAU = 2*math.pi
INDIGO = (124,140,255)
WHITE = (244,246,255)
GREEN = (91,183,154)

def rgba(color, alpha=1): return (*color, round(255*alpha))
def pt(p): return (round(p[0]*S), round(p[1]*S))
def cubic(a,b,c,d,t):
 u=1-t
 return (u*u*u*a[0]+3*u*u*t*b[0]+3*u*t*t*c[0]+t*t*t*d[0], u*u*u*a[1]+3*u*u*t*b[1]+3*u*t*t*c[1]+t*t*t*d[1])

def paths(commands):
 pieces=[]; piece=[]; curr=(0,0); start=None
 for cmd in commands:
  if cmd[0]=='M':
   if piece: pieces.append(piece)
   curr=cmd[1:]; start=curr; piece=[curr]
  elif cmd[0]=='L': curr=cmd[1:]; piece.append(curr)
  elif cmd[0]=='C':
   b,c,d=cmd[1:3],cmd[3:5],cmd[5:7]
   n=max(12,int((math.dist(curr,b)+math.dist(b,c)+math.dist(c,d))/3))
   piece += [cubic(curr,b,c,d,i/n) for i in range(1,n+1)]
   curr=d
  elif cmd[0]=='Z': piece.append(start); curr=start
 if piece: pieces.append(piece)
 return pieces

class Art:
 def __init__(self): self.im=Image.new('RGBA',(640*S,640*S))
 def line(self,points,color=INDIGO,alpha=.85,width=5,offset=(0,0)):
  points=[pt((x+offset[0],y+offset[1])) for x,y in points]
  layer=Image.new('RGBA',self.im.size); d=ImageDraw.Draw(layer)
  w=max(1,round(width*S)); d.line(points,fill=rgba(color,alpha),width=w,joint='curve')
  r=w/2
  for x,y in (points[0],points[-1]): d.ellipse((x-r,y-r,x+r,y+r),fill=rgba(color,alpha))
  self.im.alpha_composite(layer)
 def path(self,commands,color=INDIGO,alpha=.85,width=5,offset=(0,0)):
  for p in paths(commands): self.line(p,color,alpha,width,offset)
 def disc(self,x,y,r,color=INDIGO,alpha=.85):
  layer=Image.new('RGBA',self.im.size); d=ImageDraw.Draw(layer)
  d.ellipse(((x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S),fill=rgba(color,alpha))
  self.im.alpha_composite(layer)
 def circle(self,x,y,r,color=INDIGO,alpha=.85,width=5,start=0,end=TAU):
  n=max(32,int((end-start)*r/2)); p=[(x+r*math.cos(start+(end-start)*i/n),y+r*math.sin(start+(end-start)*i/n)) for i in range(n+1)]
  self.line(p,color,alpha,width)
 def erase(self,commands,offset=(0,0)):
  mask=Image.new('L',self.im.size); d=ImageDraw.Draw(mask)
  for p in paths(commands): d.polygon([pt((x+offset[0],y+offset[1])) for x,y in p],fill=255)
  self.im.paste((0,0,0,0),(0,0),mask)
 def finish(self):
  im=self.im.resize((640,640),Image.Resampling.LANCZOS)
  a=im.getchannel('A').point(lambda x: x if x>=3 else 0)
  a.paste(0,(0,601,640,640)); im.putalpha(a)
  # RGB under fully transparent pixels is zero, for clean downstream compositing.
  clean=Image.new('RGBA',im.size); clean.paste(im,(0,0)); pixels=clean.load()
  for y in range(640):
   for x in range(640):
    if pixels[x,y][3]==0: pixels[x,y]=(0,0,0,0)
  return clean

def rover(i):
 t=TAU*i/8; bob=-3.5+3.5*math.cos(t); a=Art()
 # One coherent chassis; right-hand nose and sensor establish travel direction.
 shell=[('M',133,433),('C',106,430,94,405,98,375),('L',113,292),('C',120,248,148,226,192,226),('L',377,226),('C',421,226,438,249,459,276),('L',505,312),('C',526,328,536,350,536,377),('C',536,405,519,430,491,434),('L',133,433),('Z',)]
 # Soft suspension travel, stationary wheel centres.
 for x in [193,443]:
  a.path([('M',x-22,425+bob),('L',x-12,455+bob),('L',x+12,471),('L',x,505)],alpha=.55,width=4)
 # Antenna is short relative to the body, with a green pin-sized presence lamp.
 antx=214+3*math.sin(t)
 a.path([('M',247,226),('C',244,191,235,155,antx,110)],width=4,offset=(0,bob))
 a.disc(antx,103+bob,7,GREEN,.94)
 a.path(shell,alpha=.9,width=5.5,offset=(0,bob))
 a.path([('M',119,285),('C',131,246,153,231,192,231),('L',377,231),('C',410,231,431,251,445,271)],WHITE,.83,1.7,(0,bob))
 # Minimal functional inset, plus one round forward sensor eye.
 a.path([('M',154,302),('L',264,302),('C',282,302,293,313,293,330),('L',293,372),('C',293,388,282,398,266,398),('L',154,398),('C',140,398,133,387,135,373),('L',144,315)],alpha=.40,width=2.8,offset=(0,bob))
 a.path([('M',164,327),('L',217,327)],WHITE,.35,2,(0,bob))
 a.path([('M',160,345),('L',247,345)],alpha=.45,width=2,offset=(0,bob))
 a.path([('M',156,363),('L',205,363)],alpha=.4,width=2,offset=(0,bob))
 a.circle(462,344+bob,33,INDIGO,.9,4)
 a.circle(462,344+bob,23,WHITE,.65,2)
 a.disc(471,341+bob,10,WHITE,.92)
 a.disc(476,336+bob,3,WHITE,.95)
 # Two big clean wheels: eight stationary dim spokes, one rotating white marker.
 for x in [193,443]:
  # Hide the chassis and spring behind each wheel without opaque artwork fills.
  wheelmask=[('M',x+91.5,505.25)]
  wheelmask += [('L',x+91.5*math.cos(q*TAU/100),505.25+91.5*math.sin(q*TAU/100)) for q in range(1,101)]
  wheelmask.append(('Z',)); a.erase(wheelmask)
  a.circle(x,505.25,91.5,INDIGO,.9,5.5)
  a.circle(x,505.25,81,INDIGO,.34,2)
  a.circle(x,505.25,91.5,WHITE,.78,1.4,start=3.6,end=5.55)
  for k in range(8):
   angle=TAU*k/8
   pts=[]
   for r in range(18,74,2):
    th=angle+.18*(r/74)**2
    pts.append((x+r*math.cos(th),505.25+r*math.sin(th)))
   a.line(pts,INDIGO,.6,2.8)
  # Positive screen-space angles rotate clockwise, one 45 degree step/frame.
  pts=[]
  for r in range(18,74,2):
   th=t+.18*(r/74)**2
   pts.append((x+r*math.cos(th),505.25+r*math.sin(th)))
  a.line(pts,WHITE,.8,2.8)
  a.circle(x,505.25,16,INDIGO,.85,3.5)
  a.disc(x,505.25,4.5,WHITE,.9)
  a.disc(x+81*math.cos(t),505.25+81*math.sin(t),3.2,WHITE,.9)
 return a.finish()

def comet(i):
 t=TAU*i/8; a=Art(); cx=482; cy=543-2.5*(1-math.cos(t))
 # Tail is a single continuous bundle; phases drift, but particles keep identities.
 for k in range(7):
  pts=[]; upper=(k-3)*7.2
  for j in range(141):
   u=j/140
   x=150+u*321
   env=math.sin(math.pi*u)
   y=cy+upper*(.9+.4*(1-u))+env*(9*math.sin(t+u*TAU*1.1+k*.52))
   pts.append((x,y))
  # Smooth taper through short segments; no wide blur or shadow outside the paths.
  for j in range(len(pts)-1):
   u=j/140
   alpha=(.08+.43*u)*(.65+.35*math.cos(t+k*.6)**2)
   a.line(pts[j:j+2],WHITE if k==3 else INDIGO,alpha,1.0+1.0*u)
 # Fixed particle identities, smoothly orbiting tiny local ellipses; no random respawn.
 for k in range(24):
  u=(k+.5)/24
  x=142+u*305+6*math.sin(t+k*1.62)
  band=math.sin(k*2.4)*(14+29*(1-u))
  y=cy+band+4*math.sin(t+k*.9)
  shimmer=.32+.32*(.5+.5*math.sin(t+k*1.4))
  r=1.3+1.1*((k*7)%11)/10
  a.disc(x,y,r,WHITE if k%5==0 else INDIGO,shimmer)
 # Compact orb: 84 px core, with only a 3 px inner rim. Alpha falls inside the edge.
 for radius in range(43,0,-1):
  v=1-radius/43
  mix=v**.6
  color=tuple(round(INDIGO[c]*(1-mix)+WHITE[c]*mix) for c in range(3))
  a.disc(cx,cy,radius,color,.07+.09*v)
 a.circle(cx,cy,42,INDIGO,.65,2.2)
 a.circle(cx,cy,39,WHITE,.65,1.4,start=-1.05,end=1.05)
 a.disc(cx+5,cy-1,19,WHITE,.78)
 a.disc(cx+8,cy-4,11,WHITE,.92)
 return a.finish()

NAMES={'08':'08-rover-agent','09':'09-comet-wisp','10':'10-line-hare'}
PROMPTS={
 '08':'Original tiny robot rover, right-facing: rounded asymmetric chassis, two large wheels with eight evenly spaced fixed dim spokes, one bright marker spoke and rim dot rotating clockwise 45 degrees per frame, slight body bob, one round sensor eye, a short antenna with one tiny #5bb79a light. Crisp #7c8cff and white line art, 4-6 px main strokes, transparent. Eight frames, seamless loop, y=600 ground, fixed scale, no text or logos, no broad halo.',
 '09':'Abstract right-moving white-indigo comet wisp: compact 84 px orb gliding low near y=590, a 300 px tail trailing left, fine continuous streaks and fixed particles with seamless periodic shimmer. Transparent, restrained #7c8cff / white only, no broad halo, no text.',
 '10':'Original right-facing hare, long ears swept back, elegant indigo contour and selective white core, full eight-phase gallop with gathered and extended poses. Transparent, fixed anatomy, clean 5 px strokes, ground contact y=600, no text, no costume, no logos, no broad halo.'}

def write(option):
 folder=OUT/NAMES[option]; folder.mkdir(parents=True,exist_ok=True)
 renderer=globals()[{'08':'rover','09':'comet','10':'hare'}[option]]
 frames=[renderer(i) for i in range(8)]
 for i,im in enumerate(frames,1): im.save(folder/f'f{i}.png')
 sheet=Image.new('RGBA',(2560,1280))
 for i,im in enumerate(frames): sheet.paste(im,((i%4)*640,(i//4)*640))
 sheet.save(folder/'sheet.png')
 black=Image.new('RGBA',sheet.size,(0,0,0,255));black.alpha_composite(sheet)
 black.convert('RGB').resize((1280,640),Image.Resampling.LANCZOS).save(TMP/f'{option}-review.png')
 previews=[]
 for frame in frames:
  canvas=Image.new('RGBA',(640,640),(0,0,0,255));canvas.alpha_composite(frame)
  previews.append(canvas.convert('RGB'))
 previews[0].save(TMP/f'{option}-loop.gif',save_all=True,append_images=previews[1:],duration=[60,60,60,70]*2,loop=0,disposal=2)
 check=[]
 for i,im in enumerate(frames,1):
  bb=im.getbbox(); assert im.mode=='RGBA' and im.size==(640,640)
  assert bb and bb[0]>=28 and bb[1]>=28 and bb[2]<=612 and bb[3]<=612,bb
  check.append({'frame':i,'bbox':bb})
 assert renderer(0).tobytes()==renderer(8).tobytes(),'loop phase does not close'
 # Embed complete renderer so every final folder is independently reproducible.
 script=Path(__file__).read_text()
 notes=f'''# {NAMES[option]}\n\nMethod: deterministic original authored paths and analytic motion, rendered at 2560×2560 then downsampled once with Lanczos to 640×640. No generated model output, no upscaling, no external artwork or character references. The geometric master is embedded in the script. All stroke detail is fixed to its parent anatomy; motion uses one 8-phase period. No outer glow.\n\n## Exact design prompt\n\n{PROMPTS[option]}\n\n## Commands\n\nThe script below was written with a quoted shell heredoc (`cat > /private/tmp/bonk-agents-runner/render_08_10.py <<'PY'`), with the exact embedded script as its body.\n\n```sh\npython3 /private/tmp/bonk-agents-runner/render_08_10.py --option {option}\n```\n\nPillow 10.4.0. The same command writes the frames, sheet, notes, a temporary black review sheet, and a temporary black GIF. No other dependencies. Contact y=600 is the bottom raster row; a tiny resampling tail below this is cleared. Entire first/last 28 px of every edge is transparent. Loop closure is checked by rendering phase 8 and requiring byte equality with phase 0. The app supplies bloom.\n\n## Frame geometry verification\n\n```json\n{json.dumps(check,indent=2)}\n```\n\n## Exact full source\n\n```python\n{script}\n```\n'''
 (folder/'notes.md').write_text(notes)
 print(json.dumps({'option':option,'sheet':str(folder/'sheet.png'),'checks':check}))

def limb(a, joints, widths, alpha=.9, white=False, draw=True):
 # A tapered organic ribbon around a fixed four-joint skeleton. Smooth boundary
 # uses Catmull-Rom sampling, with stable width at each anatomical landmark.
 left=[]; right=[]
 for j,p in enumerate(joints):
  before=joints[max(0,j-1)]; after=joints[min(len(joints)-1,j+1)]
  dx=after[0]-before[0];dy=after[1]-before[1]; length=max(1,math.hypot(dx,dy))
  nx=-dy/length;ny=dx/length
  left.append((p[0]+widths[j]*nx,p[1]+widths[j]*ny))
  right.append((p[0]-widths[j]*nx,p[1]-widths[j]*ny))
 def spline(points):
  curve=[]
  for j in range(len(points)-1):
   p0=points[max(0,j-1)];p1=points[j];p2=points[j+1];p3=points[min(len(points)-1,j+2)]
   for step in range(20):
    t=step/20;t2=t*t;t3=t2*t
    curve.append(tuple(.5*((2*p1[c])+(-p0[c]+p2[c])*t+(2*p0[c]-5*p1[c]+4*p2[c]-p3[c])*t2+(-p0[c]+3*p1[c]-3*p2[c]+p3[c])*t3) for c in range(2)))
  return curve+[points[-1]]
 l=spline(left);r=spline(right)
 outline=l+[right[-1]]+list(reversed(r))+[left[0]]
 if draw:
  a.line(outline,INDIGO,alpha,5)
  if white: a.line(l[10:],WHITE,.61,1.4)
 return outline

def hare(i):
 i=i%8;t=TAU*i/8; a=Art()
 # Two airborne phases per asymmetric gallop; all anatomy uses the same master.
 bob=[0,-18,-29,-13,0,-11,-21,-9][i]
 lean=[0,-.025,-.035,.005,.025,.02,0,-.01][i]
 def tr(p):
  x,y=p; ox=x-340;oy=y-360
  return (340+ox*math.cos(lean)-oy*math.sin(lean),360+ox*math.sin(lean)+oy*math.cos(lean)+bob)
 def cmds(seq):
  result=[]
  for c in seq:
   vals=[c[0]]
   for k in range(1,len(c),2): vals.extend(tr((c[k],c[k+1])))
   result.append(tuple(vals))
  return result
 def path(seq,color=INDIGO,alpha=.9,width=5): a.path(cmds(seq),color,alpha,width)
 def disc(x,y,r,color=INDIGO,alpha=.9):
  x,y=tr((x,y)); a.disc(x,y,r,color,alpha)
 # Key poses move joint locations, never redraw the character between frames.
 # The endpoints include the planted forefeet (phases 3,4) and hindfoot (phase 0).
 fore=[[(430,421),(466,425),(490,441)],[(464,416),(524,454),(550,469)],[(465,444),(513,515),(536,535)],[(433,469),(450,575),(478,593)],[(391,465),(373,575),(401,593)],[(379,435),(352,504),(386,510)],[(400,421),(382,458),(416,467)],[(421,424),(435,441),(463,450)]]
 hind=[[(263,461),(177,549),(133,592)],[(241,428),(136,466),(86,496)],[(248,403),(134,412),(81,431)],[(284,426),(201,444),(153,468)],[(309,467),(290,492),(250,520)],[(303,471),(355,511),(405,540)],[(276,447),(344,505),(384,565)],[(259,447),(282,548),(323,586)]]
 # Far limbs are phase-shifted by one frame and inset, kept visibly quieter.
 farf=fore[(i+1)%8];farh=hind[(i+1)%8]
 fj=[tr((407,369))]+[(x-13,y-15) for x,y in farf]
 hj=[tr((220,405))]+[(x+10,y-14) for x,y in farh]
 limb(a,hj,[24,18,8,5],.35)
 limb(a,fj,[12,10,5,4],.38)
 # Small hare tail, one only. Rounded tuft, no fox brush.
 path([('M',180,368),('C',160,348,135,353,131,370),('C',127,388,146,401,167,393)],alpha=.65,width=4.5)
 # Swept long ears are part of the rigid head. Their tips are laid rearward.
 far_ear=[('M',426,254),('C',410,221,349,156,283,100),('C',272,92,266,101,272,115),('C',303,181,365,251,412,273)]
 near_ear=[('M',416,253),('C',383,222,309,149,232,88),('C',219,79,214,85,220,101),('C',246,163,321,242,392,278)]
 path(far_ear,alpha=.58,width=4.5)
 path(near_ear,width=5.5)
 path([('M',226,96),('C',277,145,348,219,402,257)],WHITE,.64,1.6)
 path([('M',254,126),('C',289,172,337,222,379,255)],alpha=.45,width=2.3)
 # Body and face silhouette. A broad haunch, narrowing ribcage and long muzzle.
 body=[('M',179,424),('C',156,403,157,366,181,340),('C',212,306,249,298,292,304),('C',331,309,352,324,378,310),('C',394,301,398,280,409,259),('C',422,238,447,239,468,252),('C',483,260,490,271,499,281),('C',515,285,535,295,541,306),('C',546,315,537,327,521,333),('L',491,340),('C',477,345,469,359,459,376),('C',442,405,422,423,394,429),('C',363,435,341,430,319,439),('C',278,469,222,462,196,446)]
 # One union silhouette removes artificial root seams and crossing body edges.
 # Far limbs remain quiet lines behind the opaque mask; output itself is line-only.
 near_hind=limb(a,[tr((229,404))]+hind[i],[29,21,9,5.5],.92,True,False)
 near_fore=limb(a,[tr((426,374))]+fore[i],[13,11,6,4],.92,True,False)
 mask=Image.new('L',a.im.size); md=ImageDraw.Draw(mask)
 for p in paths(cmds(body+[('Z',)])):
  md.polygon([pt(q) for q in p],fill=255)
 for p in (near_hind,near_fore): md.polygon([pt(q) for q in p],fill=255)
 a.im.paste((0,0,0,0),(0,0),mask)
 # Morphological edge at fourfold resolution: 5 px symmetric contour.
 edge=ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(21)),mask.filter(ImageFilter.MinFilter(21)))
 edge=edge.point(lambda v:round(v*.90))
 ink=Image.new('RGBA',a.im.size,(*INDIGO,0));ink.putalpha(edge);a.im.alpha_composite(ink)
 path([('M',170,373),('C',180,329,235,299,286,308),('C',332,314,355,327,382,312)],WHITE,.78,1.6)
 path([('M',415,257),('C',431,242,450,246,468,258),('C',483,267,488,277,497,286),('C',515,290,531,298,537,308)],WHITE,.82,1.6)
 # Mask the root seam with anatomical curve, not a second outline across the torso.
 path([('M',209,370),('C',244,354,278,370,285,399),('C',293,428,272,447,251,450)],alpha=.65,width=3.5)
 path([('M',423,354),('C',410,369,409,388,414,405)],alpha=.5,width=2.8)
 # One attentive eye, a small nose, and one fine cheek arc; no extra markings.
 x,y=tr((481,282)); a.circle(x,y,7.5,INDIGO,.9,2.7); a.disc(x+1.5,y-1,3.5,WHITE,.95)
 path([('M',536,304),('L',540,309),('L',535,313)],WHITE,.9,2.3)
 path([('M',510,321),('C',503,327,494,328,485,325)],alpha=.55,width=2.2)
 return a.finish()

if __name__=='__main__':
 parser=argparse.ArgumentParser()
 parser.add_argument('--option',choices=['08','09','10'],required=True)
 write(parser.parse_args().option)
```
