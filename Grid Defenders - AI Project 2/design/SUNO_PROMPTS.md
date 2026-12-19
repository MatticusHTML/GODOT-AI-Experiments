# Suno prompts for Grid Defenders

The menu song in the game right now is a placeholder made with ElevenLabs (`assets/music/menu.ogg`).
These are for making the real ones in Suno. Paste each box into the matching Suno field.
Make 2 or 3 versions of each and keep the best. To use one in the game, save it as
`design/raw_music/menu.mp3` (or `mission.mp3`) and run `python tools/ship_audio.py music menu` to turn it into a clean loop.

---

## 1. Main menu: "Quiet Orbit" (the chill one you asked for)

**Styles**

```
chill space ambient synthwave, 84 bpm, warm analog pads, slow arpeggiated synth, soft sidechained kick, deep round sub bass, glassy bell lead, distant radio chatter textures, wide stereo, dreamy, hopeful, calm, orbit at night, video game main menu, seamless loop, instrumental
```

**Lyrics**

```
[Instrumental]
[Intro: soft pads, distant radio static]
[Verse: slow arpeggio, warm bass, light kick]
[Chorus: glassy bell melody, pads open up]
[Bridge: everything drops to pads and a single bell]
[Chorus: full, warm, hopeful]
[Outro: pads fade back to the arpeggio so it loops]
```

**Weirdness**

```
30%
```

**Style Influence**

```
75%
```

**Exclude styles (if your Suno has this box)**

```
vocals, singing, choir, heavy drums, distorted guitar, EDM drop
```

---

## 2. Mission theme: "Grid Scramble" (bonus, for in-flight)

**Styles**

```
heroic space action, 140 bpm, driving synth bass, punchy live drums, bright brass stabs, soaring synth lead, orchestral strings, 90s arcade space shooter energy, determined and fun, big hooky melody, instrumental, loopable
```

**Lyrics**

```
[Instrumental]
[Intro: drum fill, brass stab]
[Verse: driving bass, staccato strings]
[Chorus: soaring lead melody, full brass]
[Breakdown: drums and bass only, radio beeps]
[Chorus: lead melody, octave higher]
[Outro: loops back to the verse]
```

**Weirdness**

```
35%
```

**Style Influence**

```
70%
```

---

## 3. Boss theme: "Gatekeeper" (bonus, for later)

**Styles**

```
dark sci-fi boss battle, 150 bpm, pounding taiko and electronic drums, menacing low brass, gritty distorted synth bass, urgent string ostinato, alarm-like synth, tense and huge, video game boss fight, instrumental, loopable
```

**Lyrics**

```
[Instrumental]
[Intro: alarm synth, taiko hits]
[Verse: string ostinato, low brass]
[Chorus: full drums, distorted bass, brass melody]
[Bridge: sudden quiet, heartbeat drum]
[Chorus: everything, louder]
[Outro: loops back to the verse]
```

**Weirdness**

```
40%
```

**Style Influence**

```
70%
```

---

**Tips**
- Lower Weirdness (20 to 30%) sticks closer to the styles; higher (45%+) gets stranger ideas.
- Higher Style Influence follows the style tags more strictly. If a version comes out too generic, drop it to about 60%.
- If Suno sneaks in vocals, add "no vocals" to the end of the Styles box.
