# Visual Styles and Kinetics Library

A playable shelf of art styles, movement feels, ragdolls and game-feel tricks. Built to browse, then lift pieces out for
real games. Everything is drawn and made by code: no image files, no sound files.
Made in Godot 4.8 (GDScript).

## Run it

Double-click **`Play.bat`**. The first launch takes a few seconds to set itself up.

- If it crashes at start or shows a black window (screen recorders like Bandicam and OBS can do this), use
  **`Play (safe graphics).bat`**.
- Or open this folder in Godot 4.8 and press F5.
- Jump straight into one demo: `godot --path . -- --demo=platformer` (ids are in the table below).

## In the menu

Arrow keys or mouse to pick a tile, Enter or click to play, Q / E (or the shoulder buttons) to switch category.
Inside a demo: **Esc** back to the menu, **R** restart it, **H** hide / show the controls card, **F3** fps, **F11** fullscreen.

## The demos

| Tile | id | What it shows | Files you need |
| --- | --- | --- | --- |
| Ragdoll Sandbox | `ragdoll_2d` | Floppy 2D dummies. Grab and fling, cannon, explosions, gravity flip, slow-mo | `lib/ragdoll2d.gd`, kit, shake_camera, synth |
| Ragdoll Arena 3D | `ragdoll_3d` | 3D crash-test dummies (joints with limits), grab spring, cannonballs, blasts | `lib/ragdoll3d.gd`, kit3d, shake_camera_3d |
| Platformer Feel | `platformer` | Coyote time, jump buffer, variable jump, apex hang, squash and stretch. Toggle the forgiveness to feel it | inner class `Player`, blob |
| Twin-Stick | `twin_stick` | Move + aim, dash with i-frames and afterimages, recoil, juicy shots | inner classes `Player`, `Enemy` |
| Low-G Floaty | `floaty` | Moon gravity (live `[` `]`), glide, air boost | inner class `Player`, blob |
| Arcade Racer | `racer` | Arcade vs realistic grip, handbrake drift, skid marks, boost, speed-zoom camera | inner class `Car` |
| Grapple Swing | `grapple` | Rope constraint, reel, release with speed, sagging rope | inner class `Player` |
| Dash + Wall-Run | `dash_wall` | 8-way air dash, wall slide, wall jump, stamina wall-run | inner class `Player` |
| Tank Controls | `tank` | Hull and turret steered separately, recoil, tracks, shoveable crates and barrels | inner class `Tank` |
| Rolling Ball | `rolling_ball` | Physics marble by torque, jump, boost, chase camera, moving platform | inner classes `Ball`, `ChaseRig` |
| Hover Glider | `hover` | Four-spring hover over a heightmap, drift grip, self-righting, boost with FOV kick | inner class `Ship` |
| Juice Lab | `juice_lab` | Seven game-feel ingredients you can toggle one by one, or all at once with J | the effect functions |
| Camera Lab | `camera_lab` | Locked, smooth, look-ahead, deadzone and speed-zoom cameras on one level | `update_camera()` |
| Art Style Lab | `style_lab` | One 3D scene in 12 looks, plus a gallery to compare them side by side | the shaders in `shaders/` |
| Sprite Shaders | `sprite_shaders` | Outline, hit flash, dissolve, hologram, palette swap, jelly, mosaic, glitch, shine | `shaders/sprite_fx.gdshader` |

### "GODOT 4.8 BUILT-INS" tab: what the engine already gives you

These tiles show features that are **built into Godot 4.8**, so you know what you do NOT need to download or buy an asset for.
Each tile shows the node or setting it is about (green text) on the tile and in the controls card, and every script starts with a
header comment naming the node and its important properties. Names were checked against the real 4.8 on this PC.

| Tile | id | Built-in feature | What you see |
| --- | --- | --- | --- |
| Trail3D Ribbons | `trail3d` | `Trail3D` | Sword swipe, projectile trails and tire tracks. Width, lifetime, limit mode, alignment, fade and taper all live |
| Makima vs Cubic | `anim_curves` | `Animation.INTERPOLATION_MAKIMA` | Same keys through linear, cubic and Makima curves, with measured overshoot (Makima is usually calmer but not always) |
| Contact Shadows | `contact_shadows` | `Light3D.shadow_contact_shadows_allow` | Split screen, off vs on. It is a light setting, not a separate node |
| Retro PS1 / N64 | `retro_ps1` | `SubViewportContainer.stretch_shrink`, a small vertex shader | Low-res, vertex wobble, 15-bit dither, fog, N64 blur, each toggleable |
| Jolt Physics | `jolt_physics` | Project Settings, Physics, 3D, Jolt Physics | Stable brick wall, a 70 m/s ball that cannot tunnel through a paper-thin wall, a chain, 60-ball rain, live physics stats |
| AnimTree Signals | `anim_observers` | `AnimationNodeObserverOneShot`, `...Transition`, `...BlendSpace` | A live event log as punches, stance changes and walk/run zones fire signals, which trigger sounds and sparks |
| Bone Scaling | `bone_scale` | `Skeleton3D.set_bone_skin_scale`, `BoneSpaceAdjuster3D` | Three characters resized three ways: pose scale, skin scale, skin scale with the adjuster moving the joints |
| IK Playground | `ik_playground` | `TwoBoneIK3D`, `FABRIK3D`, `LookAtModifier3D` | Drag balls: hands, tail tip, a look-at target and the feet. I toggles IK, C crouches with feet planted |
| Spring Bones | `spring_bones` | `SpringBoneSimulator3D` | Hair and a tail that swing on their own. Floppy, normal and stiff presets, plus wind |
| Bone Ragdoll | `physical_ragdoll` | `PhysicalBoneSimulator3D`, `PhysicalBone3D` | A skinned character flips between animation and ragdoll. (The two plain ragdoll tiles use RigidBody nodes instead) |

The 3D character in these demos is built by code (`lib/rig3d.gd`: a Skeleton3D, one skinned mesh and six animations), so they
work with no model files. With your own imported character you add the same modifier nodes under its Skeleton3D.

## How to reuse something in your own game

Each demo is one script (`demos/<group>/<id>.gd`) plus a tiny scene. The controller or effect you want is either a
**clearly marked inner class** at the bottom of the file (with its tunable numbers in a `const` block at the top
of that class, labelled "the feel") or one of the small files in `lib/` and `shaders/`.

1. Copy the file(s) from the table above. Shared helpers are small, copy what the header comment of the script lists
   after `NEEDS:`.
2. Make sure the actions exist. `lib/kin_input.gd` registers `kin_left`, `kin_right`, `kin_up`, `kin_down`, `kin_jump`,
   `kin_dash`, `kin_fire`, `kin_alt`, `kin_action` for keyboard, mouse and gamepad. Call `KinInput.setup()` once, or map
   your own actions to those names.
3. After copying a file that has a `class_name` into a project, open it in the editor once (or run
   `godot --headless --import`) so Godot learns the new class names.
4. Change the `const` numbers and run. That is the tuning workflow.

### The shared pieces (`lib/`)

| File | Gives you |
| --- | --- |
| `kin_input.gd` | The input actions above, keyboard + gamepad |
| `kit.gd` | `Kit.platform`, `Kit.burst` (particles), `Kit.pop_text`, `Kit.ring`, `Kit.hit_stop`, `Kit.backdrop`, `Kit.smooth` |
| `blob.gd` | A character that squashes and stretches on a damped spring (`blob.punch(Vector2(.3, -.3))`) |
| `shake_camera.gd` / `shake_camera_3d.gd` | Trauma shake, zoom punch, look-ahead follow / FOV kick |
| `synth.gd` | Retro sound effects made from math: `Synth.play(self, "jump")` |
| `ragdoll2d.gd` / `ragdoll3d.gd` | The two ragdolls |
| `kit3d.gd` | 3D boxes with collision, sky + sun + glow in one call, particle bursts, an orbit camera (`Kit3D.orbit`) |
| `rig3d.gd` | A skinned, animated character made purely by code (skeleton, mesh, idle / walk / run / punch / crouch / wave), with optional tail and hair bones |

### The shaders (`shaders/`)

| File | Look | How to use it |
| --- | --- | --- |
| `style_toon.gdshader` | Banded cel lighting, rim glow | Material on any mesh. Set `bands` |
| `style_outline.gdshader` | Black outlines (inverted hull) | Set as the **Next Pass** of a toon material |
| `style_flat.gdshader` | Low-poly flat facets | Material on any mesh |
| `style_neon.gdshader` | Glowing wireframe | Material, plus a glow-enabled Environment |
| `style_sun.gdshader` | Striped synthwave sun | On a QuadMesh far away |
| `post_style.gdshader` | Pixel-art palette, Game Boy, CRT, sketch, paper cut, halftone, blueprint | On a SubViewportContainer showing your 3D view. Set `mode`. For chunky pixels also set `stretch_shrink` |
| `sprite_fx.gdshader` | Nine 2D sprite effects | On a Sprite2D. Set `mode` and the uniforms listed at the top |
| `style_ps1.gdshader` | PS1 / N64 material: vertex snapping, vertex lighting, nearest textures | Material on any mesh; pair with a small SubViewport and `post_style` mode 8 |
| `backdrop.gdshader` | Animated full-screen backdrops | `Kit.backdrop(self, kind)` |

## Folder map

```
Play.bat, Play (safe graphics).bat   launchers
project.godot
app/        the menu, the host that runs a demo, the demo list (registry.gd)
demos/      ragdoll/  movement/  juice/  styles/  builtin/     one script + one scene per demo
lib/        small shared helpers (see above)
shaders/    all the shaders
tests/      scripted checks (not needed in a game). See docs/TESTING.md
docs/       notes
```

## Add your own demo

1. Put `my_demo.gd` (extends Node2D, Node3D or Control) and a scene in `demos/`.
2. Add one entry to `app/registry.gd` (title, tagline, controls, icon id).
3. Run it from the menu, or `-- --demo=my_demo_id`.

## Credits

The 16-color palette in the style lab is "Sweetie 16" by GrafxKid. Everything else here was written for this library.
