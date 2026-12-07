#!/usr/bin/env python3
"""CI check of the bundled adhkar dataset (owner-approved Hisn al-Muslim, decision D16).

The data must be exactly what import_hisnmuslim.py produces from the checksummed snapshot, every
entry must carry the full approval record, and Quran passages must be verse references (shown from
the official KFGQPC text), never typed text.
"""
from pathlib import Path
import json
import subprocess
import sys

r = Path(__file__).resolve().parents[1]
result = subprocess.run([sys.executable, str(r / "tools/import_hisnmuslim.py"), "--check"])
assert result.returncode == 0, "dataset differs from the snapshot import"

s = json.loads((r / "data/waqar_adhkar_candidates_ar.json").read_text(encoding="utf-8"))
p = json.loads((r / "data/public_release.json").read_text(encoding="utf-8"))
cs = {c["id"]: c["hisnChapterNumber"] for c in s["categories"]}
ids = [x["id"] for x in s["entries"]]
assert s["schemaVersion"] == 2 and len(ids) == len(set(ids)) and len(ids) >= 90
assert p["entries"] == ids
for x in s["entries"]:
    assert x["categoryId"] in cs and x["source"]["chapterNumber"] == cs[x["categoryId"]], x["id"]
    assert 0 < x["repeatCount"] <= 1000, x["id"]
    assert x["bodyAr"] is None and x["quranRef"] is None and x["segments"], x["id"]
    for seg in x["segments"]:
        assert ("text" in seg) != ("quran" in seg), x["id"]
        if "text" in seg:
            assert seg["text"].strip() and "﴿" not in seg["text"].replace("﴿الم﴾", ""), x["id"]
    assert x["review"]["textStatus"] == "approved" and x["review"]["repeatStatus"] == "approved", x["id"]
    assert x["review"]["reviewer"] and x["review"]["reviewDate"], x["id"]
    assert x["rights"]["status"] == "cleared_for_app_distribution", x["id"]
    assert x["rights"]["evidenceUrl"].startswith("https://") and x["publishApproved"], x["id"]
    if x["categoryId"] in ("ruqyah_quran", "sick_quran"):
        # D193: the ruqyah verses are verse references only, from the official KFGQPC text.
        assert x["source"]["chapterNumber"] == 0 and x["source"]["onlineSource"] is None, x["id"]
        assert all("quran" in seg or seg["text"] == "بسم الله الرحمن الرحيم" for seg in x["segments"]), x["id"]
        assert x["rights"]["evidenceUrl"] == "https://qurancomplex.gov.sa/quran-dev/", x["id"]
    elif x["categoryId"] in ("ruqyah_prophet", "ruqyah_jibril"):
        # D196: Riyad al-Salihin as binbaz.org.sa gives it, checked against data/binbaz_riyad.
        assert x["source"]["chapterNumber"] == 0 and x["source"]["onlineSource"].startswith("https://binbaz.org.sa/"), x["id"]
        assert all("text" in seg for seg in x["segments"]), x["id"]
    else:
        assert x["source"]["onlineSource"].startswith("https://hisnmuslim.com/i/ar/"), x["id"]
print("PASS: {} approved adhkar in {} categories; Quran passages by verse reference only".format(len(ids), len(cs)))
