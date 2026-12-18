# Asset scripts (development only, never shipped)

These read API keys at run time from environment variables
(`OPENAI_API_KEY`, `ELEVENLABS_API_KEY`) or from a key folder outside this project.
No keys are stored here. They skip any file that already exists, so delete the
file you want to replace first. **Running them spends API credits.**

```
python tools/gen_portraits.py
python tools/gen_audio.py
python tools/make_font.py
python tools/make_icon.py
```
