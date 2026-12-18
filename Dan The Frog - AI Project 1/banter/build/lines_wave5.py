"""Fifth wave, stage F: a "passing" line for EVERY driver passing EVERY other driver (and the Boss), so no pairing is left blank.

Hand-written pair lines already cover many pairs (waves 1 to 3). For the rest, each driver has two short templates in their own
voice that use the other driver's name and one visible detail from their portrait or car (shades, headphones, the hearse...).
Pairs that already have a hand-written line are skipped. The two templates alternate by target so neighbours do not sound identical.
"""

# roster id -> (short name, a visible detail, in plain words, always usable after "the")
TARGETS = {
    "final_boss": ("Boss", "hearse"), "kaeru": ("Dan", "sunglasses"), "yurei": ("Vera", "dark look"), "tora": ("Rocco", "tiger shirt"),
    "kaminari": ("Kaz", "white jacket"), "raijin": ("Mika", "red hair"), "oni": ("Jax", "mustache"), "shogun": ("Lou", "gold chain"),
    "hikari": ("Goldie", "gold sequins"), "samurai": ("Jin", "pilot cap"), "akuma": ("Zara", "snake jacket"), "denki": ("Glitch", "green pixels"),
    "tsubame": ("Rei", "headphones"), "hotaru": ("Pip", "tiny car"), "kitsune": ("Yuki", "fur collar"), "tanuki": ("Moose", "trucker cap"),
    "ryusei": ("Nova", "visor"), "sakura": ("Hana", "pearls"), "gaijin": ("Dex", "shades"), "umi": ("Coral", "necklace"),
    "taifun": ("Omar", "beard"), "mecha": ("Tess", "goggles"), "shinobi": ("Ken", "serious face"), "koi": ("Lin", "bubblegum"),
    "fuji": ("Bjorn", "blond hair"),
}
SPEAKERS = {   # banter speaker key -> roster id
    "dan": "kaeru", "vera": "yurei", "rocco": "tora", "kaz": "kaminari", "mika": "raijin", "jax": "oni", "lou": "shogun",
    "goldie": "hikari", "jin": "samurai", "zara": "akuma", "glitch": "denki", "rei": "tsubame", "pip": "hotaru", "yuki": "kitsune",
    "moose": "tanuki", "nova": "ryusei", "hana": "sakura", "dex": "gaijin", "coral": "umi", "omar": "taifun", "tess": "mecha",
    "ken": "shinobi", "lin": "koi", "bjorn": "fuji",
}
TEMPLATES = {
    "dan":    ["{n}! Love the {h}! Ribbit!", "Hop hop, {n}! Nice {h}!"],
    "vera":   ["{n}. The {h}. Cute. Passing.", "{n}. Nice {h}. Shame about the speed."],
    "rocco":  ["{N}! THE {H}?! SEE YA!", "{N}! LOVE THE {H}! BYE!"],
    "kaz":    ["Sorry, {n}! Love the {h}!", "Great driving, {n}! And the {h}!"],
    "mika":   ["{n}. The {h}? Cute. Move.", "{n}. Nice {h}. Still slow."],
    "jax":    ["{n}, nice {h}. Still slower, pal.", "Love the {h}, {n}. Eat my dust."],
    "lou":    ["{n}! I love the {h}! Bye bye!", "Ha ha! {n}, the {h}! Great look!"],
    "goldie": ["{n}, darling, the {h}? Adorable.", "Darling {n}, the {h} is almost as good as mine."],
    "jin":    ["{n}! The {h}! Reminds me of my youth!", "Ha ha, {n}! Fine {h}!"],
    "zara":   ["{n}. Pretty {h}. Pretty prey.", "{n}. The {h} won't save you."],
    "glitch": ["{n}'s {h}? Rare drop!", "Nice {h}, {n}! Epic skin!"],
    "rei":    ["{n}, the {h}? That's a mood.", "Smooth {h}, {n}. Passing on the beat."],
    "pip":    ["{n}! I love the {h}! Bye bye!", "Wow, {n}! The {h}! So cool!"],
    "yuki":   ["{n}, the {h}? Cute. Frozen yet?", "Nice {h}, {n}. Stay chilly."],
    "moose":  ["Nice {h}, {n}. Eat my dust.", "{n}, the {h}? Heh. Not bad."],
    "nova":   ["{n}. The {h} won't slow me.", "{n}. Clean pass. Nice {h}."],
    "hana":   ["Oh, {n}, dear, what a lovely {h}!", "Pardon me, {n} dear. The {h} is divine!"],
    "dex":    ["Nice {h}, {n}. Mine's cooler.", "{n}, the {h}? Not bad. Still passing."],
    "coral":  ["Love the {h}, {n}! Catch ya later!", "Cool {h}, {n}! Ride the wave!"],
    "omar":   ["{n}, the {h} is no match for discipline.", "{n}. A fine {h}. Passing."],
    "tess":   ["Ooh, {n}, the {h}! Needs a tune-up!", "{n}! Nice {h}! Zoom!"],
    "ken":    ["{n}. The {h}. Noted.", "{n}. Passing. Nice {h}."],
    "lin":    ["Cool {h}, {n}. Whatever.", "{n}, the {h}? Sure. Bye."],
    "bjorn":  ["{n}, the {h} looks good. I pass kindly.", "A fine {h}, {n}, friend."],
}


def make_pairs(existing: set) -> list:
    """existing = {(speaker, target roster id)} that already have a hand-written line. Returns [(speaker, {key: [line]})]."""
    out = []
    for sp, own in SPEAKERS.items():
        table = {}
        for i, (tid, (name, hook)) in enumerate(TARGETS.items()):
            if tid == own or (sp, tid) in existing:
                continue
            tpl = TEMPLATES[sp][i % 2]
            table[f"pass_driver:{tid}"] = [tpl.format(n=name, h=hook, N=name.upper(), H=hook.upper())]
        if table:
            out.append((sp, table))
    return out
