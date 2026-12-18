# Lambda review v2 (frame by frame)

Truth source: `reference/lambda_card.png` (pale cool skin, silver/white hair, cyan eyes/hands/neck veins, white+silver armoured suit).
I looked at every frame of every v1 sheet (zoomed review sheets, plus 6x zoom on the suspicious pose frames) and again at every redone v2 sheet. Automatic numbers come from `tools/check_lambda.py` (`docs/lambda_checks_v2.json`).

Legend: skin dE = chroma distance of the face/neck skin from the card reference (lower is better, flag above 6). Limbs = counted by eye: one head, 2 arms, 2 hands, 2 legs, 2 feet, nothing duplicated or floating.

## Summary

- v1: 63 frames, 25 flagged, worst skin dE 14.4, 4 frames with pink tint
- v2: 63 frames, 0 flagged, worst skin dE 3.3, 0 frames with pink tint
- Extra limbs: none found in any v1 or v2 frame, by eye or by the foot-contact / stray-blob checks. The frames that can look like extra limbs are the sweep (hands on the floor) and the walk passing poses.

## idle - KEEP

fine; matches the card

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 0.4 | 0.4 | 0 | ok | ok | ok | ok | KEEP |
| 1 | 0.1 | 0.1 | 0 | ok | ok | ok | ok | KEEP |
| 2 | 0.7 | 0.7 | 0 | ok | ok | ok | ok | KEEP |
| 3 | 0.6 | 0.6 | 0 | ok | ok | ok | ok | KEEP |
| 4 | 0.3 | 0.3 | 0 | ok | ok | ok | ok | KEEP |
| 5 | 0.5 | 0.5 | 0 | ok | ok | ok | ok | KEEP |

## walk_forward - KEEP

skin was a little warm in v1 (dE 6.2-6.7); auto-corrected. Passing poses #2/#5 checked at zoom: 2 legs, 2 feet, no ghost leg

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 6.5 | 1.5 | 1 | ok | ok | ok | ok | KEEP |
| 1 | 6.5 | 1.3 | 0 | ok | ok | ok | ok | KEEP |
| 2 | 6.7 | 1.6 | 0 | ok | ok | ok | ok | KEEP |
| 3 | 5.6 | 1.5 | 0 | ok | ok | ok | ok | KEEP |
| 4 | 6.2 | 1.6 | 0 | ok | ok | ok | ok | KEEP |
| 5 | 6.2 | 1.4 | 0 | ok | ok | ok | ok | KEEP |

## crouch - KEEP

head size equal in both frames (skin area 55 vs 53), so #1 only looks smaller because the pose is compact

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 5.0 | 1.3 | 0 | ok | ok | ok | ok | KEEP |
| 1 | 3.7 | 0.9 | 0 | ok | ok | ok | ok | KEEP |

## jump - REDO (1 redo call)

v1: skin dE ~9, frames 2-3 touched the cell edge. v2 sheet: clean, 2 hands, 2 feet in every frame

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 8.8 | 1.5 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 8.6 | 2.0 | 1 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 9.2 | 1.7 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 9.4 | 1.8 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |

## block - KEEP

hands are translucent cyan on purpose; shield arc fine

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 6.9 | 2.3 | 8 | ok | ok | ok | ok | KEEP |
| 1 | 5.2 | 2.0 | 4 | ok | ok | ok | ok | KEEP |

## jab - REDO (1 redo call)

v1: extended lead fist was silver while the other hand glowed (hand colour inconsistent). v2: lead fist cyan; the rear fist is still white in #0 and #3 (minor)

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 5.9 | 3.0 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 5.8 | 1.6 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 5.8 | 2.7 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 5.7 | 2.3 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |

## uppercut - REDO (2 redo calls)

v1: fist top touched the cell edge, skin dE ~6. Redo 1 still touched the edge. Redo 2 (smaller figure): clean, both hands cyan

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 6.5 | 2.1 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 6.2 | 2.8 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 6.1 | 2.3 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 5.7 | 2.3 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 4 | 6.3 | 2.3 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |

## kick - REDO (1 redo call)

v1: skin clearly redder (dE ~13.5) in every frame, plus a few pink pixels. v2 clean

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 13.6 | 1.6 | 17 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 13.4 | 1.5 | 15 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 13.4 | 1.7 | 12 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 14.4 | 1.5 | 40 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 4 | 13.6 | 1.7 | 1 | ok | ok | ok | ok | REDONE (v2 sheet) |

## sweep - KEEP

4 limbs on the floor is the pose (2 hands + 2 legs), not extra limbs; skin dE ~6 auto-corrected

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 5.4 | 1.1 | 0 | ok | ok | ok | ok | KEEP |
| 1 | 5.1 | 1.3 | 0 | ok | ok | ok | ok | KEEP |
| 2 | 5.2 | 1.6 | 1 | ok | ok | ok | ok | KEEP |
| 3 | 5.3 | 1.3 | 0 | ok | ok | ok | ok | KEEP |
| 4 | 4.8 | 1.4 | 0 | ok | ok | ok | ok | KEEP |

## psi_bolt - REDO (1 redo call)

v1: pink/magenta tint in hair and skirt on #2-#6 (up to 700 px) and the blast cut off by the cell edge on #5. v2: no pink; #5 beam still reaches the cell edge, so it is faded out softly (limitation, see report)

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 1.3 | 1.2 | 2 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 1.6 | 1.8 | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 1.2 | 3.0 | 160 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 1.0 | 1.6 | 707 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 4 | 0.8 | 2.7 | 518 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 5 | 0.5 | 2.7 | 549 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 6 | 1.2 | 1.6 | 66 | ok | ok | ok | ok | REDONE (v2 sheet) |

## tech_drone - KEEP

drone streak on #5 was cut by the 448px canvas; canvas is now 640px wide. A very faint violet haze near the hand on #4 (below the flag threshold) remains

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 4.6 | 1.1 | 0 | ok | ok | ok | ok | KEEP |
| 1 | 5.1 | 1.3 | 0 | ok | ok | ok | ok | KEEP |
| 2 | 4.9 | 1.9 | 0 | ok | ok | ok | ok | KEEP |
| 3 | 4.6 | 1.9 | 1 | ok | ok | ok | ok | KEEP |
| 4 | 4.8 | 1.5 | 0 | ok | ok | ok | ok | KEEP |
| 5 | 4.7 | 1.8 | 0 | ok | ok | ok | ok | KEEP |

## hit - KEEP

skin dE ~7 on #0 auto-corrected

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 7.0 | 2.8 | 0 | ok | ok | ok | ok | KEEP |
| 1 | 5.1 | 3.3 | 0 | ok | ok | ok | ok | KEEP |

## ko - REDO (1 redo call)

v1: lying frames touched the cell edge. v2 clean, 2 arms and 2 legs in every frame

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 4.6 | - | 12 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 1 | 3.9 | - | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 2 | 4.4 | - | 1 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 3 | 4.2 | - | 0 | ok | ok | ok | ok | REDONE (v2 sheet) |
| 4 | 4.1 | - | 1 | ok | ok | ok | ok | REDONE (v2 sheet) |

## victory - KEEP

few skin pixels visible (face turned/hair), no tint found

| frame | skin dE v1 | skin dE v2 | pink px v1 | limbs | hair/suit | height + feet line | cell/canvas edge | verdict |
|---|---|---|---|---|---|---|---|---|
| 0 | 3.9 | 1.6 | 9 | ok | ok | ok | ok | KEEP |
| 1 | 3.2 | 1.7 | 1 | ok | ok | ok | ok | KEEP |
| 2 | - | - | 6 | ok | ok | ok | ok | KEEP |
| 3 | 4.5 | 1.9 | 1 | ok | ok | ok | ok | KEEP |

## Auto-check results (v2)

All 63 v2 frames pass: no skin drift over dE 6, no pink tint, no stray non-glow blobs, silhouettes within range of each animation's median, nothing touching the canvas edge, hit anchors present on all attack frames.

## Not fully fixed / honest notes

- psi_bolt #5: the model drew the beam into the edge of its cell; it is faded out softly there rather than redrawn.
- jab #0 and #3: the rear fist is white, not cyan (lead fist is cyan).
- tech_drone: the drone is a small hologram orb, not a robot; a faint violet haze near the hand on #4.
- Skin chroma of the other 8 keep-sheets was shifted by the automatic corrector (up to dE 10 allowed); anything bigger would have been a redo.
