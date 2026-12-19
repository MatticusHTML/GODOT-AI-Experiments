# Stick Crime 6

A rough-draft stickman crime sandbox set in a made-up chain of Florida Keys. A private parody for fun: original
stickman art, original characters, stock voices. Not affiliated with anyone.

## How to play

Double-click **Play.bat**. The first start takes a little longer while Godot imports the files.
If the screen stays black or it crashes, use **Play (safe graphics).bat** instead.

Double-click **The Project So Far.bat** for a progress report: a page with videos, GIFs and screenshots of every
mechanic, recorded from the game itself. The first time it records them (about 5 minutes, in a hidden Godot window
that never takes focus). Run `"The Project So Far.bat" rebuild` to record them again after changing the game. The
videos are kept outside the repo, in `D:\GODOT - Hard Drive Assetts\Stick Crime 6 - Project So Far`.

All three launchers find Godot 4.8 on the work laptop or the home PC (or set `GODOT_EXE` to its path).

## Who's who

- **Dusty** (you): a broke jet-ski repo man with a bamboo staff.
- **Sol** (your partner, default): ex-bartender with a plan for everything. Swap her for **Kay** (pure chaos with a
  phone) in Settings.
- **Big Deb** runs the Kwik Stick (snacks, drinks, bandages).
- **Rosa** runs the Conch Shack (real food).
- **Earl** runs the Bait & Tackle (weapons and ammo, and a shotgun under the counter).
- **Tank** runs the Swole Shoal Gym (work out to get stronger and run longer).
- **Captain Lou** pours drinks at The Salty Stick on Gator Key.
- **Gator Gary** lives in a trailer by the gator pond and carries a sword.
- **Moonbeam** surfs on Flamingo Key. **Brandi** films herself on the Mango Key beach.
- The **Deputy** and his friends show up when your heat goes up.

## Controls

```
ON FOOT
  WASD move      Shift run      Space jump
  Mouse look     Left click attack / shoot
  Right click aim (guns)     1-6 or wheel: weapons
  E talk / use      Q shop      T chat with partner
  F get in a car (or pull the driver out)
IN A CAR
  W gas   S brake / reverse   A D steer
  Space handbrake      H horn      F get out
ANYWHERE
  M or Tab map      Esc pause
```

## What's in it

- Four islands joined by the Overseas Highway bridges, a sandbar, shallow water you can wade in.
- Cel-shaded stickmen on a real skeleton: big cartoon eyes, thin ink limbs, clothes, hats and hair, a thin dark
  outline. They move with 43 motion-captured style clips (walk, jog, sprint, punches, sword and staff swings, pistol
  aim and shoot, driving, sitting, flinches, falling over) instead of the old code-made wobble.
- Running with stamina, swimming-ish wading, jumping.
- Fists, bamboo staff, sword, pistol, SMG, shotgun. Head shots do extra damage.
- Health, food and drink bars. Run out of food or drink and you start losing health. Lie on a beach towel to heal.
- Blood: sprays, splats on the ground, wounds on the stickmen, drips when badly hurt (can be turned off in Settings).
- Cars (sedan, pickup, convertible, buggy, sheriff cruiser) with crash damage, dents, falling bumpers, smoke, fire
  and explosions. You can pull drivers out.
- Ragdolls: run someone over and they go fully limp (11 physics bones joined like a skeleton) and fly off with the
  car's speed, while the car keeps going and takes only a scuff. Explosions throw people too. Survivors get back up.
- Heat level 0 to 5: deputies on foot, then cruisers that chase you. Hide for a while and it cools off.
- Crabs, flamingos, iguanas, pelicans, dolphins and a very territorial gator.
- 84 voiced lines across 16 voices, with subtitles.
- No in-game music. The main menu plays the Suno theme (`assets/music/menu_theme.ogg`, looping, fades out when
  you hit Play). The prompt is in `design/SUNO_PROMPT.md`, the untouched original in `design/music_source/`.

## Folders

- `scripts/` all the game code (everything is built in code, the scenes are just empty roots)
- `assets/voices/` the voice clips, `data/dialogue.json` the lines and subtitles
- `assets/anim/` the stickman skeleton (`stick_rig.scn`, 31 bones) and its moves (`stick_moves.res`, 43 clips, under
  1 MB). Baked by `tools/bake_anims.gd` from the Universal Animation Library 1 and 2 by Quaternius (CC0). The raw
  pack is not in this project; the tool reads it from the asset library without changing it.
  These two files are not in the public repo. Rebuild them with:
  `ANIM_GLB=<...>/UAL1.glb ANIM_GLB2=<...>/UAL2.glb godot --headless --path . -s tools/bake_anims.gd`
  (the .glb files are under `3D/Animations/Quaternius_Universal_Animation_Library*/Unreal-Godot/` in the asset library).
- `tools/` the scripts that wrote and recorded the lines (they read the ElevenLabs key from your key folder, never
  from this project)
  `tools/report/` builds the progress report (`make_report.ps1` records `tests/showcase.gd`, `report.html` is the page)
- `design/` cost notes, the Suno prompt, raw voice takes
- `tests/` checks that run on a scratch copy so your saved settings are never touched:
  `bash tests/run_tests.sh sync`, then `flow` (headless play-through, 38 checks) or `look` (screenshots). `tests/stick_probe.gd` renders a sheet of
  stickmen in every pose.

Settings are saved in Godot's user folder for "Stick Crime 6".
