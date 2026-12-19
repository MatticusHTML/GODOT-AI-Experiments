"""Every voiced line in Stick Crime 6. Run this file to rebuild data/dialogue.json.

Each line: (speaker, group, spoken text). Words in [square brackets] are acting cues for the voice model
(laughs, sighs...). They are spoken as a sound, not read out, and they are left out of the subtitles.
The game picks lines by speaker + group, e.g. ("sol", "car") when the partner rides along.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

SPEAKERS = {
    "dusty":    {"name": "Dusty",            "title": "you, a broke jet-ski repo man"},
    "sol":      {"name": "Sol",              "title": "your partner, ex-bartender, all hustle"},
    "kay":      {"name": "Kay",              "title": "your other partner, chaos with a phone"},
    "earl":     {"name": "Earl",             "title": "Earl's Bait & Tackle (and other bait)"},
    "deb":      {"name": "Big Deb",          "title": "Kwik Stick, night shift since forever"},
    "tank":     {"name": "Tank",             "title": "Swole Shoal Gym"},
    "gary":     {"name": "Gator Gary",       "title": "lives in a trailer with Chomps"},
    "moon":     {"name": "Moonbeam",         "title": "surfer, philosopher, unemployed"},
    "rosa":     {"name": "Rosa",             "title": "Rosa's Conch Shack"},
    "brandi":   {"name": "Brandi",           "title": "beach influencer, 31 followers"},
    "lou":      {"name": "Captain Lou",      "title": "The Salty Stick, stool number 3"},
    "deputy":   {"name": "Deputy",           "title": "Stick County Sheriff"},
    "grumpy":   {"name": "Local",            "title": ""},
    "scared_m": {"name": "Local",            "title": ""},
    "scared_f": {"name": "Local",            "title": ""},
    "chill_f":  {"name": "Local",            "title": ""},
}

LINES = [
    # --- you ---
    ("dusty", "eat", "Mm. Gas station gourmet."),
    ("dusty", "drink", "[sighs] Oh, that hits the spot."),
    ("dusty", "crash", "Who put that there?!"),
    ("dusty", "hurt", "Ow! Okay, okay!"),
    ("dusty", "fight", "You picked the wrong stick, buddy."),
    ("dusty", "gym", "One more rep... [grunts] nope."),
    ("dusty", "carjack", "Sorry, pal. I need this more than you."),
    ("dusty", "cops", "Oh great. The deputies."),
    ("dusty", "broke", "I'm broke. Like, stick broke."),
    # --- partner one: Sol ---
    ("sol", "greet", "Took you long enough. Let's go make some bad decisions."),
    ("sol", "chat", "Rule one in the Keys: never trust a guy with a boat and no fish."),
    ("sol", "chat", "I used to pour drinks at the Salty Stick. Now I pour gasoline on our problems."),
    ("sol", "chat", "You and me, Dusty. Partners in crime, with better tans."),
    ("sol", "fight", "Oh, you wanna go? Let's go!"),
    ("sol", "hurt", "[gasps] He hit me! Do something!"),
    ("sol", "car", "Drive like you stole it. Because you did."),
    ("sol", "crash", "Dusty! Eyes on the road!"),
    ("sol", "cops", "Deputies! Lose them, lose them!"),
    ("sol", "eat", "Grab me a key lime pie while you're in there."),
    # --- partner two: Kay ---
    ("kay", "greet", "Heyyy! I brought snacks and zero plan!"),
    ("kay", "chat", "I wrestled a gator once. Well, it was a log. But it fought back."),
    ("kay", "chat", "My followers think I'm a lifestyle influencer. My lifestyle is crimes."),
    ("kay", "chat", "If we get caught, I'm saying you kidnapped me. Lovingly."),
    ("kay", "fight", "[screams] Get him! Get him!"),
    ("kay", "hurt", "Ow! That's going in my story!"),
    ("kay", "car", "Faster! I wanna feel my face peel off!"),
    ("kay", "crash", "[laughs] Again! Do that again!"),
    ("kay", "cops", "Oh no, cops! Act natural! [whispers] Natural!"),
    ("kay", "eat", "Ooh, get me the blue drink. The radioactive one."),
    # --- Earl, bait shop on the docks (sells the weapons) ---
    ("earl", "chat", "Well, look who washed up. You here for bait, or for the other bait?"),
    ("earl", "chat", "I sell worms, tackle, and absolutely nothing illegal. [chuckles]"),
    ("earl", "chat", "Three boats, two ex-wives, one alibi. Life is good in the Keys."),
    ("earl", "chat", "You want work? Keep your head down and your sunscreen up."),
    ("earl", "chat", "Don't touch the cooler. The cooler is not fish."),
    ("earl", "shop", "Take a look. Cash only, no questions."),
    # --- Big Deb, Kwik Stick ---
    ("deb", "chat", "Welcome to Kwik Stick. Don't touch the hot dogs, they bite back."),
    ("deb", "chat", "Honey, I've worked this register through four hurricanes and one alien."),
    ("deb", "chat", "You buyin', or just here for the air conditioning?"),
    ("deb", "chat", "We got chips, sodas, and a slushie that'll change your life."),
    ("deb", "robbed", "Oh, not again. Take it, take it! Just don't touch my scratch-offs!"),
    ("deb", "shop", "What'll it be, sugar?"),
    # --- Tank, the gym ---
    ("tank", "chat", "Bro! Welcome to Swole Shoal! Do you even lift, bro?"),
    ("tank", "chat", "Leg day is every day when you live on an island, bro."),
    ("tank", "chat", "I named my biceps Salt and Pepper. 'Cause they season the beach."),
    ("tank", "chat", "[sniffles] Sorry bro. I just... I love protein so much."),
    ("tank", "gym", "Push it! Push it! Yeah, bro!"),
    # --- Gator Gary ---
    ("gary", "chat", "Don't mind Chomps. He only eats tourists. You a tourist?"),
    ("gary", "chat", "I been bit forty-two times. Forty-three if you count my ex."),
    ("gary", "chat", "Florida ain't a state, man. It's a vibe with a swamp."),
    ("gary", "chat", "[laughs] You ever ride a gator to the drive-thru? Changes ya."),
    ("gary", "chat", "Government says I can't keep a gator in my bathtub. Watch me."),
    # --- Moonbeam, surfer ---
    ("moon", "chat", "Duuude. The waves are flat, but the vibes are gnarly."),
    ("moon", "chat", "The flamingos told me a secret, man. They're not really pink."),
    ("moon", "chat", "I don't own a watch. Time is just a wave you haven't caught."),
    ("moon", "chat", "Careful out there, bro. The pelicans are organizing."),
    # --- Rosa, conch shack ---
    ("rosa", "chat", "Fresh conch fritters! Fried in love and a little hot sauce."),
    ("rosa", "chat", "My key lime pie is a family secret. Grandma would haunt me."),
    ("rosa", "chat", "You look hungry, mijo. Too skinny! You're literally a stick!"),
    ("rosa", "shop", "Sit, sit. What can I get you?"),
    # --- Brandi, beach ---
    ("brandi", "chat", "Oh my god, are you in my shot? Move, I'm going live."),
    ("brandi", "chat", "Hey besties! Today I'm reviewing sand. It's... grainy."),
    ("brandi", "chat", "If you hit like, I'll let a crab pinch me. Fan request."),
    ("brandi", "chat", "[gasps] Is that a fight? Hold on, let me get my ring light."),
    # --- Captain Lou, the bar ---
    ("lou", "chat", "Sit down, kid. Let me tell you about the one that got away."),
    ("lou", "chat", "Fifty years on these waters. Still can't swim. Never needed to."),
    ("lou", "chat", "Bartender! Another one for me, and none for my liver."),
    ("lou", "shop", "What're you drinking? First round's on you."),
    # --- deputies ---
    ("deputy", "alert", "Stop right there, stickman!"),
    ("deputy", "alert", "Put the weapon down! Now!"),
    ("deputy", "alert", "Freeze! Sheriff's department!"),
    ("deputy", "chase", "Suspect is heading for the bridge!"),
    ("deputy", "chat", "Alright, move along. Nothing to see here."),
    # --- folks on the street ---
    ("grumpy", "bump", "Hey! Watch where you're going!"),
    ("grumpy", "bump", "Do you mind?!"),
    ("grumpy", "chat", "Unbelievable. Tourists."),
    ("scared_m", "panic", "[screams] Help! Somebody help!"),
    ("scared_m", "panic", "Please! I've got kids! Well... a cat!"),
    ("scared_m", "panic", "Don't hurt me, man!"),
    ("scared_f", "panic", "[screams] Get away from me!"),
    ("scared_f", "panic", "Somebody call the deputies!"),
    ("scared_f", "panic", "Oh my god, he's crazy!"),
    ("chill_f", "chat", "Hey there. Nice day, huh?"),
    ("chill_f", "chat", "Love the stick figure. Very lean."),
    ("chill_f", "chat", "Beach is that way, hon."),
]


def subtitle(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"\[[^\]]*\]", "", text)).strip()


def build() -> list:
    rows, count = [], {}
    for speaker, group, text in LINES:
        key = f"{speaker}_{group}"
        count[key] = count.get(key, 0) + 1
        line_id = f"{key}_{count[key]}"
        rows.append({"id": line_id, "speaker": speaker, "group": group, "text": text, "sub": subtitle(text),
                     "file": f"res://assets/voices/{line_id}.ogg"})
    return rows


if __name__ == "__main__":
    rows = build()
    out = {"speakers": SPEAKERS, "lines": rows}
    (ROOT / "data" / "dialogue.json").write_text(json.dumps(out, indent=1, ensure_ascii=False), encoding="utf-8")
    print(len(rows), "lines,", sum(len(r["text"]) for r in rows), "characters")
