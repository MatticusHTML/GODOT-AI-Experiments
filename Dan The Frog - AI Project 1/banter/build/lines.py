"""The banter lines (the only place they are written) and the builder for lines.json + lines_readable.md.

    python build/lines.py

Each line: id, speaker, trigger, target, text (what is spoken, tags allowed), subtitle_text (tags removed),
file, characters.  Triggers:
  grid_start, take_lead, lose_lead, pass, got_passed, boost_use, wall_hit, last_place, comeback,
  final_stretch, close_finish, race_win, race_lose            (everyone)
  pass_driver  + target = the driver that was just passed      (speaker passing a specific driver)
  grid_greet   + target = roster driver id                     (Boss welcomes each driver by name)
  boss_*       = the Final Boss's own situations
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
import lines_wave2 as w2  # noqa: E402
import lines_wave3 as w3  # noqa: E402
import lines_wave4 as w4  # noqa: E402
import lines_wave5 as w5  # noqa: E402
import lines_wave6 as w6  # noqa: E402
import lines_wave7 as w7  # noqa: E402
import lines_wave8 as w8  # noqa: E402

CAST = {
    "boss":  {"name": "Final Boss",    "driver_id": "final_boss", "portrait": "final_boss", "color": "#ff1f3d", "voice": "N2lVS1w4EtoT3dr4eOWO", "eight_bit": True,
              "vibe": "menacing, melodramatic 8-bit villain"},
    "dan":   {"name": "Dan The Frog",  "driver_id": "kaeru", "portrait": "kaeru", "color": "#aaff00", "voice": "TX3LPaxmHKxFdv7VOQHJ", "eight_bit": False,
              "vibe": "excitable, goofy, swamp pride"},
    "vera":  {"name": "Vera Night",    "driver_id": "yurei", "portrait": "yurei", "color": "#c77dff", "voice": "pFZP5JQG7iQjIQuC4Bku", "eight_bit": False,
              "vibe": "cool, smooth, deadpan"},
    "rocco": {"name": "Rocco Blaze",   "driver_id": "tora",  "portrait": "tora",  "color": "#ffff3f", "voice": "SOYHLrjzK2X1ezoPC6cr", "eight_bit": False,
              "vibe": "loud trash-talker, big energy"},
}

# trigger -> [lines]; the target (a driver id) goes after the trigger as "trigger:target"
BOSS = {
    "grid_greet:kaminari": ["Welcome, Kaz Mori. I have been expecting you."],
    "grid_greet:raijin": ["Mika Sato. Your turbo will not save you."],
    "grid_greet:tsubame": ["Rei Tanaka. Turn up your music. I prefer silence."],
    "grid_greet:shogun": ["Big Lou. Smile while you can."],
    "grid_greet:hotaru": ["Pip Okada. Small car. Smaller chance."],
    "grid_greet:oni": ["Jax Vega. Style over speed. How tragic."],
    "grid_greet:kitsune": ["Yuki Frost. The cold never bothered me."],
    "grid_greet:tanuki": ["Moose Carter. Your van is no match for the Pallbearer."],
    "grid_greet:ryusei": ["Nova Lee. Burn bright. Then burn out."],
    "grid_greet:sakura": ["Hana Kimura. Elegance will not save you."],
    "grid_greet:gaijin": ["Dex Malone. Take off the sunglasses. Face your fate."],
    "grid_greet:umi": ["Coral Diaz. The tide goes out on you."],
    "grid_greet:kaeru": ["Dan The Frog. Your little green car amuses me.", "Dan The Frog. The swamp ends here."],
    "grid_greet:yurei": ["Vera Night. The darkness is mine, not yours."],
    "grid_greet:taifun": ["Omar Aziz. Four wheels drive. Zero chance."],
    "grid_greet:mecha": ["Tess Volt. Your spark ends here."],
    "grid_greet:shinobi": ["Ken Arashi. A silent opponent. I respect that."],
    "grid_greet:hikari": ["Goldie Banks. All that glitters finishes second."],
    "grid_greet:tora": ["Rocco Blaze. All noise. No victory."],
    "grid_greet:koi": ["Lin Zhao. Blow your bubble. I will pop it."],
    "grid_greet:fuji": ["Bjorn Hale. Cold north. Colder me."],
    "grid_greet:denki": ["Glitch. I will crash your system."],
    "grid_greet:samurai": ["Grandpa Jin. Legends make fine trophies."],
    "grid_greet:akuma": ["Zara Venom. Two predators. One finish line."],
    "boss_grid_start": ["Three tracks. And you still came back for more.", "Welcome to my citadel. Do not expect to leave.", "[whispers] The final race begins."],
    "boss_lead": ["Where are you, little racer?", "Too slow. Always too slow.", "I cannot even see you in my mirror.",
                  "This is not a race. This is a coronation.", "Keep up, challenger. Or do not.", "You are alone back there."],
    "boss_boost": ["FEEL THE POWER!", "[angry] WITNESS TRUE SPEED!", "Behold my engine's fury!", "The darkness accelerates!",
                   "[laughs] Try to follow this!", "BURN!"],
    "player_passes_boss": ["Impossible!", "A fluke. A glorious fluke.", "ENOUGH.", "[angry] You dare pass ME?!",
                           "That will not happen twice.", "Insolent racer!"],
    "boss_crash": ["The wall dares?!", "I will remember this, wall.", "[angry] Who built this wall?!", "A minor setback. Nothing more.",
                   "Even a throne has its bumps."],
    "boss_final_stretch": ["The throne is mine!", "Nothing stops me now!", "The end is near. For you.", "I can taste the victory.",
                           "[whispers] Almost over."],
    "boss_win": ["Another challenger crushed.", "The throne remains mine.", "[laughs] Better luck in your next life.",
                 "Beautiful. Utterly beautiful.", "Run home, little racer."],
    "boss_lose": ["Impossible... you've bested me. For now.", "No... NO!", "[angry] This is not over!", "I... underestimated you.",
                  "The throne... falls."],
    "boss_close_finish": ["So close! Too close!", "[gasps] How did you keep pace?!", "Do not celebrate yet."],
    "boss_comeback": ["I am BACK.", "Did you think I was finished?", "[laughs] The Pallbearer never rests."],
    "boss_take_lead": ["The lead is mine again.", "Back where I belong.", "[whispers] Mine."],
    "boss_taunt": ["Is that all you have?", "Pathetic.", "You amuse me.", "Do try harder."],
    "boss_win_vs_dan": ["Dan The Frog. The swamp is mine.", "Back to the pond, frog.", "[laughs] Ribbit. Now be quiet."],
    "boss_lose_vs_dan": ["A frog... has beaten me.", "Dan The Frog... I will remember that name."],
    "pass_driver:yurei": ["Your night ends here, Vera.", "Even shadows fall behind me."],
    "pass_driver:kaeru": ["Move, frog.", "[laughs] Croak all you want, frog."],
    "pass_driver:tora": ["Your noise ends here, Rocco.", "Louder does not mean faster."],
}

DAN = {
    "grid_start": ["[excited] Okay, okay, okay! Let's hop to it!", "Ribbit! Wait, that's my warm-up. Let's go!"],
    "take_lead": ["I'm in FIRST! Somebody check, I'm in first!", "Lead frog reporting for duty!"],
    "lose_lead": ["Hey! I was using that spot!", "[gasps] Who took my lead?!"],
    "pass": ["Excuse me, frog coming through!", "[laughs] Hop hop hop, see ya!"],
    "got_passed": ["Rude! But also, nice move!", "[gasps] Hey! That was MY lane!"],
    "boost_use": ["BOOOOST! Ribbit-ribbit-ribbit!", "[excited] Hold onto your lily pads!"],
    "wall_hit": ["Ow. The wall started it.", "[groans] Who put a wall there?!"],
    "last_place": ["[sighs] Okay, okay, I'm just warming up...", "Last place is just first place from the back!"],
    "comeback": ["[excited] I'm back, baby! Frog's on the move!", "Never count out the frog!"],
    "final_stretch": ["Home stretch! Hop hop hop!", "[excited] Almost there! Don't blink!"],
    "close_finish": ["Photo finish! Photo finish! I don't know who won!", "[gasps] That was TOO close! My lily pads!"],
    "race_win": ["I WON! Mom, I won!", "[laughs] Ribbit! Champion of the swamp!"],
    "race_lose": ["Okay, okay. Back to the swamp.", "[sighs] I'll get you next time. Ribbit."],
    "pass_driver:yurei": ["Vera! Look! I'm ahead of you! Somebody take a picture!"],
    "pass_driver:tora": ["Rocco! Eat my exhaust! Wait, that's your line. Eat MY exhaust!"],
    "pass_driver:final_boss": ["Hey big guy! Nice jacket! Bye!"],
}

VERA = {
    "grid_start": ["Lights down. Boost up.", "Try to keep up."],
    "take_lead": ["Front row. Naturally.", "Quiet up front. I like it."],
    "lose_lead": ["Hm. Noted.", "Enjoy it. It won't last."],
    "pass": ["Excuse me.", "Nothing personal. Okay, a little personal."],
    "got_passed": ["Bold. I respect it. For about three seconds.", "Cute. Do that again and I'll notice."],
    "boost_use": ["Boost. Engaged.", "[whispers] Let's play."],
    "wall_hit": ["That wall was in my way.", "[sighs] The wall will be dealt with."],
    "last_place": ["I'm not behind. I'm building suspense.", "[sighs] This is inconvenient."],
    "comeback": ["Interesting. I'll be doing that again.", "And now I'm interested."],
    "final_stretch": ["Quiet now. Just drive.", "Nearly there. Don't embarrass yourself."],
    "close_finish": ["Close. Too close. I dislike close.", "Too close for comfort. Not that I have any."],
    "race_win": ["As expected.", "Of course. Next question."],
    "race_lose": ["[sighs] Fine. You win this one.", "Enjoy your trophy. I'll enjoy the rematch."],
    "pass_driver:kaeru": ["Sorry, Dan. Nothing personal. Okay, a little personal."],
    "pass_driver:tora": ["Rocco, you're loud and you're behind. Pick one."],
    "pass_driver:final_boss": ["Nice jacket. Shame about the race times."],
}

ROCCO = {
    "grid_start": ["[shouting] LET'S GOOOO!", "Rocco Blaze is in the HOUSE!"],
    "take_lead": ["FIRST PLACE, BABY! Tell your friends!", "[laughs] Look at my TAILLIGHTS!"],
    "lose_lead": ["HEY! THAT'S MY SPOT!", "[shouting] Oh, you did NOT just do that!"],
    "pass": ["See ya, buddy!", "[laughs] Too slow! TOO SLOW!"],
    "got_passed": ["Cheater! ...I mean, nice. NO! CHEATER!", "[gasps] Where did you COME FROM?!"],
    "boost_use": ["NITRO! NITRO! NITRO!", "[shouting] HERE COMES THE THUNDER!"],
    "wall_hit": ["WHO PUT THAT WALL THERE?!", "[groans] My bumper! My beautiful bumper!"],
    "last_place": ["[groans] It's a warm-up, people! I'm back here ON PURPOSE!", "Don't look at me! I'm conserving energy!"],
    "comeback": ["[laughs] I'M BACK! Did you miss me?!", "Rocco never quits! NEVER!"],
    "final_stretch": ["FINISH LINE! I CAN SMELL IT!", "[shouting] LAST PUSH! GO GO GO!"],
    "close_finish": ["TOO CLOSE! MY HEART! MY HEART!", "[gasps] Who won?! WHO WON?!"],
    "race_win": ["TOLD YOU! I TOLD ALL OF YOU!", "[laughs] ROCCO BLAZE, CHAMPION!"],
    "race_lose": ["Rematch. NOW.", "[groans] I demand a recount!"],
    "pass_driver:kaeru": ["Dan! Eat my exhaust, buddy! It tastes like victory!"],
    "pass_driver:yurei": ["Vera! Say something! Anything! ...Okay, no? Cool!"],
    "pass_driver:final_boss": ["BOSS! I'm not scared of you! I'm a little scared of you!"],
}

ORDER = [("boss", BOSS), ("dan", DAN), ("vera", VERA), ("rocco", ROCCO)]

# the voice names of the first four (their ids are in CAST), then the second wave's cast
for _sid, _name in (("boss", "Callum"), ("dan", "Liam"), ("vera", "Lily"), ("rocco", "Harry")):
    CAST[_sid]["voice_name"] = _name
CAST.update(w2.NEW_CAST)
CAST.update(w3.NEW_CAST_3)

# build order: wave 1, then stage A (new drivers' own lines), then stage B (pair lines + extra Boss lines)
LAYERS = [("1", ORDER), ("A", w2.STAGE_A), ("B", [(s, t) for s, t in w2.PAIRS_B.items()] + [("boss", w2.BOSS_MORE)]),
          ("C", w3.STAGE_C), ("D", [(s, t) for s, t in w3.PAIRS_D.items()] + [("boss", w3.BOSS_D)]),
          ("E", w4.STAGE_E)]


def _existing_pairs() -> set:
    """(speaker, target roster id) pairs that already have a hand-written passing line."""
    have = set()
    sources = [(s, t) for s, t in ORDER] + list(w2.PAIRS_B.items()) + list(w3.PAIRS_D.items()) + [("boss", w3.BOSS_D)]
    for sp, table in sources:
        for key in table:
            if key.startswith("pass_driver:"):
                have.add((sp, key.split(":", 1)[1]))
    return have


# speakers use banter keys (dan, kaz...) while pair targets use roster ids; the templates' speaker keys are the banter keys
LAYERS.append(("F", w5.make_pairs(_existing_pairs())))
LAYERS.append(("G", w6.STAGE_G))
LAYERS.append(("H", w7.STAGE_H))
LAYERS.append(("S", w8.STAGE_S))


def tagless(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"\[[^\]]*\]", "", text)).strip()


def build() -> list[dict]:
    rows, counters = [], {}
    for stage, tables in LAYERS:
        for speaker, table in tables:
            for key, variants in table.items():
                trigger, _, target = key.partition(":")
                for text in variants:
                    k = (speaker, trigger, target)
                    counters[k] = counters.get(k, 0) + 1          # numbering continues, so existing ids never change
                    lead = "" if trigger.startswith(speaker + "_") else speaker + "_"   # boss_lead_1, not boss_boss_lead_1
                    ident = f"{lead}{trigger}_{target + '_' if target else ''}{counters[k]}"
                    rows.append({
                        "id": ident, "speaker": speaker, "trigger": trigger, "target": target or None,
                        "text": text, "subtitle_text": tagless(text),
                        "file": f"audio/{speaker}/{ident}.mp3", "characters": len(text),
                        "voice": CAST[speaker]["voice"], "stage": stage,
                    })
                    if ident in w8.DAN_ONLY:
                        rows[-1]["dan_only"] = True    # only played when the player is Dan The Frog
    ids = [r["id"] for r in rows]
    assert len(ids) == len(set(ids)), "duplicate ids"
    return rows


def main() -> None:
    rows = build()
    data = {"cast": CAST, "lines": rows}
    (ROOT / "lines.json").write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
    md = ["# Banter lines", "", f"{len(rows)} lines. Text in [brackets] is a performance tag (not spoken aloud). Subtitles are never shown in the game.", ""]
    for speaker in CAST:
        mine = [r for r in rows if r["speaker"] == speaker]
        md += [f"## {CAST[speaker]['name']}  ({len(mine)} lines, {sum(r['characters'] for r in mine)} characters)", f"_{CAST[speaker]['vibe']}_", ""]
        seen = []
        for r in mine:
            key = r["trigger"] + (f" -> {r['target']}" if r["target"] else "")
            if key not in seen:
                seen.append(key)
                md += ["", f"**{key}**"]
            md.append(f"- `{r['id']}`  {r['text']}")
        md.append("")
    (ROOT / "lines_readable.md").write_text("\n".join(md), encoding="utf-8")
    per = {s: sum(1 for r in rows if r["speaker"] == s) for s in CAST}
    by_stage = {st: (sum(1 for r in rows if r["stage"] == st), sum(r["characters"] for r in rows if r["stage"] == st)) for st in ("1", "A", "B", "C", "D", "E", "F", "G", "H", "S")}
    print("lines:", len(rows), per)
    print("by stage (lines, characters):", by_stage)


if __name__ == "__main__":
    main()
