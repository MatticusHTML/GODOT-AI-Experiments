# Lambda - animation test plan (The Academy Tournament)

Goal: one fully animated fighter (Lambda) at 90s-arcade frame counts (think early digitized
fighters: 4-8 frames per move, 10-12 fps, hold frames, no tweening), plus a Godot 4.8 viewer
to watch her idle, move and attack. Practice run for the pipeline, not the final game.

Reference: reference/lambda_card.png (front/side/back sheet, realistic style, silver hair,
glowing cyan eyes, white/silver armored bodysuit, cyan glowing hands and neck veins).
Original character. Keep her look exactly as the card shows.

## Character notes
- Villain support, tech super genius, psi powers. The card shows light/cyan energy powers and
  NO tech gear. So: psi = cyan light bolts/fields (card abilities). Tech = a cyan holographic
  console / drone she summons from her glowing hands. Do NOT add new costume pieces.

## Frame list v1 (about 63 character frames + 7 effect frames)
| anim            | frames | fps | loop | notes |
|-----------------|--------|-----|------|-------|
| idle            | 6 | 8  | yes | fighting stance, breathing, hair + glow pulse |
| walk_forward    | 6 | 10 | yes | |
| walk_back       | - | 10 | yes | derived: walk_forward frames reversed (no new art) |
| crouch          | 2 | 10 | no  | down, hold |
| jump            | 4 | 10 | no  | launch, rise, peak, fall (arc is done by code) |
| block           | 2 | 10 | no  | |
| jab             | 4 | 12 | no  | windup, extend, extend-hold, recover |
| uppercut        | 5 | 12 | no  | |
| kick            | 5 | 12 | no  | high kick |
| sweep           | 5 | 12 | no  | low leg sweep |
| psi_bolt        | 7 | 10 | no  | gather, thrust, release (special 1) |
| tech_drone      | 6 | 10 | no  | taps/raises hands, holo console, drone appears (special 2) |
| hit             | 2 | 10 | no  | flinch back |
| ko              | 5 | 10 | no  | stagger, fall, lie flat (last frame holds) |
| victory         | 4 | 8  | no  | |
| fx_psi_projectile | 4 | 12 | yes | on black bg, additive blend in Godot |
| fx_psi_impact   | 3 | 12 | no  | on black bg, additive blend |

## Pipeline (all scripts in tools/, run on the Windows PC, they need the OpenAI API)
1. Image model: gpt-image-2.6-sunburst via /v1/images/edits (card passed as the reference
   image) at quality medium. If edits is not supported by the model, say so and fall back
   to generations with a very detailed text description of the card.
2. ONE API call per animation: the model draws the whole animation as a grid of equal cells
   (e.g. 3 columns x 2 rows at 1536x1024) so identity and scale stay consistent inside it.
   Ask for: side view facing RIGHT, full body, same scale in every cell, feet on the same
   ground line, no cell borders, no text, no shadows, flat solid background. Try
   background transparent first; if it is not supported use pure flat magenta #FF00FF and
   key it out (rembg models are installed in ~/.u2net if keying needs help).
3. Slice into cells, remove background, then normalize: one uniform scale for the whole
   character set (pick it from idle), anchor on the feet baseline and a fixed horizontal
   pivot, save as individual PNG frames at the same canvas size (e.g. 384x384),
   assets/lambda/<anim>/<anim>_00.png ...
4. Write assets/lambda/frames.json (anim -> frame count, fps, loop) and make
   previews/<anim>.gif plus previews/contact_sheet.png so quality can be judged without Godot.
5. Never write the API key into the project. Use the same key lookup as
   "Dan The Frog - AI Project 1/tools/keys.py" (env var or the Proton Drive key folder).
   Never print the key.

## Spending rules
- Test ONE sheet first (idle), look at it, fix the prompt, then continue.
- Cap: 40 image API calls total for this task. At most ONE regeneration per animation.
- Skip files that already exist so re-runs cost nothing. No automatic retry loops.
- Report the number of calls made and a rough cost at the end.

## Godot 4.8 viewer (project in this folder, GDScript, 2D)
- Window 1280x720, dark arena floor, Lambda in the middle, AnimatedSprite2D built from
  frames.json at runtime (or a generated SpriteFrames .tres), nearest/linear filter as looks best.
- Left panel: a button per animation. Click = play. One-shots return to idle when done.
- Controls: Left/Right arrows walk (walk_forward / walk_back plays, she moves), Down = crouch,
  Up = jump (simple arc), keys J K L U I O for jab/uppercut/kick/sweep/psi_bolt/tech_drone,
  H hit, B block, space pause, comma/period step one frame, slider for speed, checkbox flip,
  label showing current anim, frame number, fps.
- psi_bolt spawns the projectile fx and flies it right; additive blend. Impact fx on wall.
- Add Play.bat like the other projects. Use TileMapLayer style rules if tiles are ever needed.
- Find the Godot 4.8 exe on this PC (folder C:\Users\Matthew\Desktop\Matthew HQ\GODOT\4.8).
  Add a small headless smoke test (like "The Marble Hunter/tests/smoke_test.gd") that loads
  every animation and checks frame counts.
- Do not git commit or push. .godot/ is already ignored by the repo.
