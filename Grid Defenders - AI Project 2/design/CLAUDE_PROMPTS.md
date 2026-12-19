# Claude prompts for Grid Defenders

Copy-paste prompts for the real game's writing. Paste one into a chat with Claude, attach
`data/characters.json` when it says to, and fill in the {curly bits}. Each prompt asks for output in a shape
the game can use directly.

---

## 1. Grow the chosen 8 into full characters

Use this right after you pick your 8.

```
I'm making an original on-rails space shooter called Grid Defenders. The player flies for Earth's defense squadron
(the "Grid"). The player picks 1 pilot and 3 AI wingmen from a roster of 8. Attached is characters.json with 16
draft characters. My final 8 are: {list the 8 ids or names}.

For each of the 8, write a character bible entry with:
- a one-line hook
- how they talk (rhythm, slang, catchphrases they would and would never say)
- what they want, what they fear, and one secret
- how they act when winning, when losing, when a wingman is in trouble, and when they are the one in trouble
- their opinion of each of the other 7 (one sentence each, honest and specific)
- 3 running jokes or habits we can call back to in missions

Keep everything original. Do not borrow from existing games, films or shows. Keep it fun, PG-13, and make sure
the 8 sound clearly different from each other when read aloud. Plain language, no em dashes.
Output as JSON: an array of objects with keys id, hook, voice_style, wants, fears, secret, behavior
(winning, losing, ally_in_trouble, self_in_trouble), opinions (id to sentence), callbacks.
```

---

## 2. Radio lines for a mission

The game plays these in the comm box. Tags in square brackets are read by ElevenLabs as delivery hints and
are hidden from the on-screen text.

```
Using the attached character bible, write in-flight radio lines for Grid Defenders mission "{mission name}":
{one paragraph on what happens in the mission, its boss and its forks}.

The squad is pilot {id} with wingmen {id}, {id}, {id}. For EACH of those 4, write lines for these moments:
mission_start, first_kill, kill_streak, took_heavy_damage, low_shield, wingman_chased_help, wingman_chased_thanks,
ring_bonus, boss_appears, boss_weak_point_hit, boss_down, retreating (shot down), mission_complete.

Rules:
- 1 or 2 lines per moment per character, each under 14 words so it fits the comm box and reads in under 4 seconds.
- Every line must sound like only that character could say it.
- Start each line with one ElevenLabs delivery tag in square brackets, like [laughs], [shouting], [deadpan],
  [whispers], [excited], [sighs]. Use at most one more tag inside the line.
- No swearing stronger than "damn". No em dashes.
Output JSON: { "{character id}": { "{moment}": ["line", "line"] } }
```

---

## 3. Squad banter (the Neon Racers style back-and-forth)

```
Using the attached character bible, write short radio banter for Grid Defenders. Each exchange is 2 to 4 lines
between 2 or 3 squad members, played during calm parts of a mission (no enemies on screen).

Write {12} exchanges for this squad: {id}, {id}, {id}, {id}. Mix it up:
- 4 that are just funny
- 3 that show a friendship or a grudge between two of them
- 3 that react to where we are: {list the mission locations}
- 2 that hint at one character's secret without saying it

Rules: each line under 16 words, one ElevenLabs delivery tag at the start of each line, no em dashes,
every exchange must end on a punchline or a small emotional beat. Make sure every pair appears at least once.
Output JSON: an array of { "id": "short_name", "where": "any|{location}", "lines": [ { "who": "id", "text": "..." } ] }
```

---

## 4. Routes and forking paths

```
Design the route map for Grid Defenders, an original on-rails space shooter where Earth is the capital and the
player's squad defends it from raiders. We have 2 missions so far: Lunar Gate (Moon far side, craters, gun turrets,
a gate-keeper boss) and Atlantic Wall (ocean at sunset over Earth, sea platforms, pylons, a heavy carrier boss).

Design 3 routes (easy, normal, hard) across about 7 missions each, with forks. A fork is chosen by something the
player does in a mission (for example: fly through every ring, save a chased wingman, destroy a hidden target,
finish under a time). For each mission give: name, place, look (sky, ground, colors), 3 set-piece moments, enemy
types, the boss and its weak points, the fork condition and where each branch leads, and which squad member
has a story moment there. Keep everything original. Plain language, no em dashes.
Output as a markdown table of missions, then a simple text map of the routes.
```

---

## 5. Voice casting notes for ElevenLabs

```
For each of these Grid Defenders characters (attached bible), write a voice casting note for ElevenLabs:
gender and age of the voice, accent, pitch, pace, texture (raspy, bright, breathy...), energy level, and
3 words a voice director would use. Then write one short test line (under 15 words) that shows off the
character's personality, starting with an ElevenLabs delivery tag. Also say if the voice should get an effect
in the game (radio, robot, synth, crystal shimmer). No em dashes.
```

---

## 6. Fixing lines that do not sound right

```
These Grid Defenders radio lines do not sound like the character yet: {paste lines with the character id}.
Rewrite each one 3 ways: punchier, funnier, and more in character. Keep each under 14 words, keep one
ElevenLabs delivery tag at the start, no em dashes. Then tell me which of the 3 you would ship and why, in one line.
```
