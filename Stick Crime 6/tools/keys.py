"""Loads API keys at run time from OUTSIDE the project.

Nothing in this file is secret. A key is looked up in this order:
  1. an environment variable (OPENAI_API_KEY or ELEVENLABS_API_KEY)
  2. the first non-empty matching .txt file in the key folder
     (override the folder with the GAME_KEY_DIR environment variable)
"""
import glob
import os
from pathlib import Path

DEFAULT_KEY_DIR = (
    Path.home() / "Proton Drive" / "matticus.headquarters" / "My files" / "openai - API Keys"
)

SOURCES = {
    "openai": ("OPENAI_API_KEY", "GODOT AI - OpenAI API Key*.txt"),
    "elevenlabs": ("ELEVENLABS_API_KEY", "Elevenlabs - GODOT AI*.txt"),
}


def get_key(service: str) -> str:
    env_name, pattern = SOURCES[service]
    value = os.environ.get(env_name, "").strip()
    if value:
        return value

    folder = Path(os.environ.get("GAME_KEY_DIR", DEFAULT_KEY_DIR))
    # Sync apps can leave an empty file next to a "(# Name clash #)" copy,
    # so take the first file that actually has something in it.
    for path in sorted(glob.glob(str(folder / pattern))):
        value = Path(path).read_text(encoding="utf-8-sig").strip()
        if value:
            return value

    raise SystemExit(f"No {service} key found. Set {env_name} or check the key folder.")
