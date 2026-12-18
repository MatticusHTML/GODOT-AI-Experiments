"""Appends the account balance (read through the connector by hand) to spend_log.txt.  python build/note_balance.py <used> <limit> [note]"""
import sys, time
from pathlib import Path
used, limit = int(sys.argv[1]), int(sys.argv[2])
note = " ".join(sys.argv[3:])
with (Path(__file__).resolve().parent.parent / "spend_log.txt").open("a", encoding="utf-8") as f:
    f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | BALANCE | account | chars=0 | used={used} | limit={limit} | remaining={limit - used} {note}\n")
print("logged remaining", limit - used)
