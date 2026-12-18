"""Read only synthetic simulator test stores created by run.zsh."""
import hashlib
import json
from pathlib import Path
import plistlib
import sqlite3
import sys

data = Path(sys.argv[1])
store = data / "Library/Application Support/default.store"
db = sqlite3.connect(store.as_uri() + "?mode=ro", uri=True)
assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
expected = {"ZATTACKRECORD": 3, "ZHEALTHEVENT": 1, "ZMEDICATION": 1, "ZMEDICATIONLOG": 2,
            "ZSYMPTOM": 1, "ZTRIGGER": 1, "ZUSERPROFILE": 1, "ZWEATHERSNAPSHOT": 1}
result = {}
for table in [*expected, "ZCUSTOMLABELCONFIG"]:
    rows = list(db.execute(f"SELECT * FROM {table} ORDER BY Z_PK"))
    if table in expected:
        assert len(rows) == expected[table], table
    else:
        assert any("模拟标签" in row for row in rows)
    result[table] = [len(rows), hashlib.sha256(repr(rows).encode()).hexdigest()]
assert db.execute("SELECT COUNT(*) FROM ZATTACKRECORD WHERE ZENDTIME IS NULL").fetchone() == (1,)
assert db.execute("SELECT ZTYPERAWVALUE FROM ZSYMPTOM").fetchone() == ("颈部僵硬",)
assert list(db.execute("SELECT ZDOSAGE FROM ZMEDICATIONLOG ORDER BY ZDOSAGE")) == [(1.25,), (2.0,)]
prefs = plistlib.loads((data / "Library/Preferences/com.xxl.migraine-note.plist").read_bytes())
result["prefs"] = {"hasCompletedOnboarding": True, "recording_comfort_mode": True, "app_theme": "深色模式"}
for key, value in result["prefs"].items():
    assert prefs.get(key) == value, key
print(json.dumps(result, ensure_ascii=False, indent=2))
