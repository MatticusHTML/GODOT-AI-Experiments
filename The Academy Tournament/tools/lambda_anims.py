"""Animation definitions for Lambda: one entry = one image-model call = one sheet of poses.

kind "char": character sheet, side view facing RIGHT, background removed.
kind "fx":   effect sheet drawn on pure black, used with additive blend in Godot.
walk_back is not here: the viewer plays walk_forward reversed (no new art).

Fields
  frames   number of poses on the sheet (cells beyond this stay empty)
  cols,rows grid layout of the sheet
  fps,loop playback in the viewer
  standing True  -> the sheet scale is matched to the idle sheet (median height)
  pivot    "torso" (centre of the upper body), "mass" (centre of everything)
  poses    one short description per cell, left-to-right, top-to-bottom
"""

SIZE = (1536, 1024)

ANIMS = {
    "idle": dict(
        frames=6, cols=3, rows=2, fps=8, loop=True, standing=True, pivot="torso",
        poses=[
            "neutral fighting stance: knees slightly bent, weight forward, both fists raised in a guard in front of the chest, hands glowing cyan",
            "same stance, chest rising slightly as she breathes in, body a few pixels taller, hair settling",
            "same stance at the top of the breath, shoulders slightly raised, cyan glow in the hands and neck a little brighter, hair lifted a touch",
            "same stance, breathing out, chest lowering, hair drifting back down",
            "same stance at the lowest point of the breath, knees bent slightly deeper, body a few pixels lower",
            "back to the neutral guard, cyan glow pulsing slightly brighter, hair swaying slightly forward",
        ]),
    "walk_forward": dict(
        frames=6, cols=3, rows=2, fps=10, loop=True, standing=True, pivot="torso",
        poses=[
            "walk cycle contact pose: front (right) foot planted ahead, back foot behind, fists raised in a guard, walking to the right",
            "walk cycle down pose: body lowest, front knee bent, back heel lifting, guard held",
            "walk cycle passing pose: back leg swinging forward past the planted leg, body highest, guard held",
            "walk cycle contact pose: the OTHER foot planted ahead, legs spread in a stride, guard held",
            "walk cycle down pose: body lowest, weight on the new front leg, back heel lifting",
            "walk cycle passing pose: trailing leg swinging forward past the planted leg, body highest, guard held",
        ]),
    "crouch": dict(
        frames=2, cols=2, rows=1, fps=10, loop=False, standing=False, pivot="mass",
        poses=[
            "going down into a crouch: knees bent about halfway, torso leaning forward a little, fists still up",
            "fully crouched low guard: deep knee bend, torso upright and compact, forearms crossed in front of the face, hands glowing cyan",
        ]),
    "jump": dict(
        frames=4, cols=2, rows=2, fps=10, loop=False, standing=False, pivot="mass",
        poses=[
            "launch: deep knee bend with arms swinging down and back, about to spring upward, still on the ground",
            "rising: both feet off the ground, legs extending down and slightly tucked, arms rising, hair streaming downward",
            "peak of the jump: knees tucked up toward the chest, fists in guard, hair floating upward",
            "falling: legs extending down to land, arms out slightly for balance, hair rising up behind her",
        ]),
    "block": dict(
        frames=2, cols=2, rows=1, fps=10, loop=False, standing=True, pivot="torso",
        poses=[
            "raising the guard: forearms lifting in front of the face, knees bending, a faint cyan shimmer starting at the hands",
            "full standing block: forearms crossed in front of the face, shoulders hunched, a translucent cyan energy field shimmering in front of her forearms, weight braced back",
        ]),
    "jab": dict(
        anchor="fist_right",
        frames=4, cols=2, rows=2, fps=12, loop=False, standing=True, pivot="torso",
        poses=[
            "jab wind-up: lead hand pulled back to the chest, shoulders twisting, glowing cyan fist",
            "jab extend: lead arm snapping straight forward to the right at shoulder height, cyan glowing fist, a short cyan streak behind the fist",
            "jab hold: arm fully extended forward, body leaning into the punch, cyan glow bright at the fist",
            "jab recover: arm pulling back to the guard, body returning upright",
        ]),
    "uppercut": dict(
        anchor=["fist_right", "fist_right", "fist_right", "top", "fist_right"], fill=0.68,
        frames=5, cols=3, rows=2, fps=12, loop=False, standing=True, pivot="torso",
        poses=[
            "uppercut wind-up: crouching down, rear fist dropped low near the hip, knees bent, looking forward",
            "uppercut launch: legs driving upward, rear fist rising from the hip, torso rotating",
            "uppercut mid: fist travelling up past the chest, body rising, cyan glow trailing the fist",
            "uppercut peak: fist punched high above the head, body fully stretched upward on her toes, bright cyan streak along the arm",
            "uppercut recover: arm coming down, body settling back toward the fighting guard",
        ]),
    "kick": dict(
        anchor="foot_right",
        frames=5, cols=3, rows=2, fps=12, loop=False, standing=True, pivot="torso",
        poses=[
            "high kick wind-up: knee of the front leg lifting, torso leaning back slightly, fists in guard",
            "high kick chamber: knee raised high to the chest, standing leg straight, ready to snap",
            "high kick extend: leg snapping out straight to the right at head height, standing leg straight, torso leaning back, hair swinging",
            "high kick hold: leg fully extended at head height, a thin cyan light arc along the leg, balanced on one foot",
            "high kick recover: leg folding back, lowering to the ground, returning toward the guard",
        ]),
    "sweep": dict(
        anchor="foot_right",
        frames=5, cols=3, rows=2, fps=12, loop=False, standing=False, pivot="mass",
        poses=[
            "low sweep wind-up: dropping into a deep crouch, one hand touching the ground, one leg starting to extend",
            "low sweep start: low crouch, one leg beginning to swing out along the floor, torso low and twisting",
            "low sweep extend: one leg fully extended straight out to the right just above the ground, other knee deeply bent, one hand braced on the floor",
            "low sweep follow-through: leg still extended low, body rotated, cyan light arc along the floor near the foot",
            "low sweep recover: pulling the leg back, rising from the crouch toward the guard",
        ]),
    "psi_bolt": dict(
        anchor="glow",
        frames=7, cols=4, rows=2, fps=10, loop=False, standing=True, pivot="torso", fill=0.72,
        poses=[
            "psi gather 1: stepping back, both hands drawn back beside the hip, small cyan light sparks forming at the palms",
            "psi gather 2: hands cupped together at the hip, a glowing cyan orb forming between the palms, eyes blazing brighter",
            "psi gather 3: the cyan orb growing bigger and brighter between both hands, hair lifting upward, cyan veins glowing on the neck",
            "psi thrust 1: lunging forward, both palms thrusting out to the right, the large cyan orb at the palms, bright flash",
            "psi thrust 2: arms fully extended forward to the right, palms open, a dazzling cyan light burst at the palms, hair blown back",
            "psi release: arms extended, bright cyan energy streaming away from the palms to the right, body braced low",
            "psi recover: lowering the arms, a few cyan sparks fading around the hands, returning toward the guard",
        ]),
    "tech_drone": dict(
        anchor="cyan_right",
        frames=6, cols=3, rows=2, fps=10, loop=False, standing=True, pivot="torso",
        poses=[
            "summon 1: raising both open hands in front of the chest, cyan light gathering around the fingers",
            "summon 2: a small translucent cyan holographic console panel (grid lines, tiny glyphs, no readable text) appearing floating in front of her hands",
            "summon 3: fingers tapping on the floating cyan holographic console, the panel larger and brighter, eyes glowing",
            "summon 4: one hand flicking up, a tiny glowing cyan holographic drone (small round hovering orb with a ring) rising out of the console above her hand",
            "summon 5: the small cyan holographic drone hovering above her raised hand, the console fading, she points forward to the right",
            "summon 6: the drone launched forward to the right as a small cyan streak, her arm extended pointing right, the console gone",
        ]),
    "hit": dict(
        frames=2, cols=2, rows=1, fps=10, loop=False, standing=True, pivot="torso",
        poses=[
            "flinch 1: head snapping back, torso leaning away from a hit from the right, eyes squeezed, arms flung slightly out",
            "flinch 2: staggered back, hunched forward with a pained grimace, one arm drawn across the torso, cyan glow flickering",
        ]),
    "ko": dict(
        frames=5, cols=3, rows=2, fps=10, loop=False, standing=False, pivot="mass",
        poses=[
            "knockout 1: struck, body bent backward, feet leaving the ground, arms flung out, cyan glow flickering",
            "knockout 2: thrown backward through the air, almost horizontal, hair streaming forward, face to the sky",
            "knockout 3: falling toward the ground flat on her back, head to the left, feet to the right, hair spread",
            "knockout 4: landing on her back, bouncing slightly, limbs loose, cyan glow dimming",
            "knockout 5: lying flat on her back on the floor, head to the left, feet to the right, arms limp at her sides, eyes closed, glow almost off",
        ]),
    "victory": dict(
        frames=4, cols=2, rows=2, fps=8, loop=False, standing=True, pivot="torso",
        poses=[
            "victory 1: straightening up from the fighting stance, arms lowering, calm confident look",
            "victory 2: one hand raised to eye level, cyan light swirling around the palm, smirking",
            "victory 3: hand extended outward, a ring of cyan light pulsing around her, hair floating, eyes glowing bright",
            "victory 4: arms crossed over the chest, chin raised, proud smile, cyan glow soft and steady",
        ]),
    # ---- effects: pure black background, additive blend in Godot ----
    "fx_psi_projectile": dict(
        kind="fx", frames=4, cols=2, rows=2, fps=12, loop=True,
        poses=[
            "a glowing cyan psi energy bolt flying to the right: bright white-cyan core, a pointed leading edge on the right, a long tapering cyan trail to the left, crackling small lightning arcs",
            "the same cyan psi bolt flying right, core slightly larger, trail wavering, arcs in different places",
            "the same cyan psi bolt flying right, core compressed, trail longer, bright sparks behind",
            "the same cyan psi bolt flying right, core pulsing bright, trail flickering, arcs at different positions",
        ]),
    "fx_psi_impact": dict(
        kind="fx", frames=3, cols=3, rows=1, fps=12, loop=False,
        poses=[
            "start of a cyan psi energy impact: a small bright white-cyan flash with short radial sparks",
            "mid impact: an expanding burst of cyan light with a ring shockwave and flying sparks",
            "end of impact: a large fading ring of cyan light with thin scattered sparks, mostly dissipated",
        ]),
}

CHAR_ORDER = [k for k, v in ANIMS.items() if v.get("kind", "char") == "char"]
FX_ORDER = [k for k, v in ANIMS.items() if v.get("kind") == "fx"]
