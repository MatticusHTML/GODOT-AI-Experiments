"""Loads the sound service key at run time from OUTSIDE the project.

Nothing in this file is secret. The key is looked up in this order:
  1. the ELEVENLABS_API_KEY environment variable
  2. the first non-empty matching .txt file in the key folder
     (override the folder with the GAME_KEY_DIR environment variable)
"""
import glob
import os
from pathlib import Path

DEFAULT_KEY_DIR = (
    Path.home() / "Proton Drive" / "matticus.headquarters" / "My files" / "openai - API Keys"
)


def get_key() -> str:
    value = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if value:
        return value

    folder = Path(os.environ.get("GAME_KEY_DIR", DEFAULT_KEY_DIR))
    # Sync apps can leave an empty file next to a "(# Name clash #)" copy,
    # so take the first file that actually has something in it.
    for path in sorted(glob.glob(str(folder / "Elevenlabs*.txt"))):
        value = Path(path).read_text(encoding="utf-8-sig").strip()
        if value:
            return value

    raise SystemExit("No sound key found. Set ELEVENLABS_API_KEY or check the key folder.")
