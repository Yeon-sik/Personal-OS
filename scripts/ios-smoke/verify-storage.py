"""Verify the installed app's WebKit store after XCUITest has killed its process."""
import json
from pathlib import Path
import sqlite3
import sys

for path in Path(sys.argv[1]).rglob("*.localstorage"):
    with sqlite3.connect(path.as_uri() + "?mode=ro", uri=True) as db:
        row = db.execute("SELECT value FROM ItemTable WHERE key=?", ("localsyncmemo:snapshot:v2",)).fetchone()
    if row is None:
        continue
    raw = row[0]
    if isinstance(raw, bytes):
        raw = raw.decode("utf-16-le" if b"\x00" in raw[:16] else "utf-8")
    data = json.loads(raw)["snapshot"]
    notes = [n for n in data["notes"] if "Local smoke memo" in (n["title"] + n["content"])]
    tasks = [t for t in data["tasks"] if t["text"] == "Local smoke task"]
    assert len(notes) == len(tasks) == 1, "Expected exactly one quick note and one task"
    assert notes[0]["id"] and tasks[0]["id"] and notes[0]["deviceId"] == tasks[0]["deviceId"]
    print("Verified both records, their IDs and the same device after two terminations.")
    break
else:
    sys.exit("The installed application has no local snapshot.")
