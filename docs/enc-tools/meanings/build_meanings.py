#!/usr/bin/env python3
"""Builds WAQAR's downloadable meanings of the Quran and Arabic tafsirs from QuranEnc.com.

USE (run again before every release):
    python3 -I build_meanings.py            read the catalogue, fetch what is new, write out/, say what changed
    python3 -I build_meanings.py --offline  rebuild out/ from cache/ without touching the site
    python3 -I build_meanings.py --check    only check the files already in out/
It needs only Python's standard library. Everything lives beside this script:
    cache/   every answer of the site, one folder for each <key>-<version>-<date>; only a new version or date is fetched again
    out/meanings/*.json.gz, out/tafsirs/*.json.gz, out/index-meanings.json, out/index-tafsirs.json
    out/catalogue.json   every key of the site and what was decided about it, with the reason

WHERE THE TEXT COMES FROM (always letter for letter)
  1. the site's sqlite file, when it offers one for that translation. It must equal the site's CSV in all 6236 verses, the CSV's
     header must carry the catalogue's key and version, and six suras are compared with the API; if one differs, the whole text is taken from the API. (The site's files write one
     space where the API sometimes has two, and none at the end of a verse; that alone is not a difference.)
  2. otherwise the public API, sura by sura;
  3. arabic_saadi only: the API answers 404, so the public browse pages are read. HTML tags are dropped, <br> is a new line.
     As-Sa'di explains some verses together. A verse with no comment of its own is [""], and the extra field "passages" gives
     the ranges [first, last] of the site for each sura. A remark between two verses ("tfs__item--note") is joined to the verse
     before it in its passage, or to the one after it when nothing is before it. "suraNotes" holds what the site has above a sura
     (Makkan or Madinan, the basmala, the title page of a volume).

LEFT OUT: incomplete translations; translations of Al-Mukhtasar and As-Sa'di, which the site lists as tafsirs; Arabic books that the
permission does not name; and the keys in LEAVE_OUT.
DEFAULT of a language: the one named in PREFER, else the Rowwad Translation Center's when complete, else the complete one that was
updated last. An edition that the King Fahd Complex itself published would come first: put its key in PREFER. On 2026-12-29 the
Complex's site had no list of its translations ("coming soon"), and QuranEnc credits it with At-Tafsir Al-Muyassar only.
MARKUP: a few texts hold HTML. <br> becomes a line break, &nbsp; a space, and <b> tags go. No word changes; the file's note says it.

The site is other people's server: at most 4 requests at once, a pause after each, 3 polite retries, nothing under /export/.
"""
import csv, datetime, gzip, hashlib, io, json, os, random, re, sqlite3, sys, time, urllib.error, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor
from html.parser import HTMLParser

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE, OUT = os.path.join(HERE, "cache"), os.path.join(HERE, "out")
SITE = "https://quranenc.com"
AGENT = "Mozilla/5.0 (compatible; content-sync/1.0)"
OFFLINE, CHECK = "--offline" in sys.argv, "--check" in sys.argv
VERSES = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,
          182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,
          46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]
assert len(VERSES) == 114 and sum(VERSES) == 6236

COMPLEX = "مجمع الملك فهد لطباعة المصحف الشريف"
SAADI = "عبد الرحمن بن ناصر السعدي"
# key: (title, publisher, source). The credit lines are the ones the permission asks for.
TAFSIRS = {"arabic_moyassar": ("التفسير الميسر", COMPLEX, COMPLEX),
           "arabic_saadi": ("تيسير الكريم الرحمن في تفسير كلام المنان (تفسير السعدي)", SAADI, SAADI),
           "arabic_yaseer": ("بيان معاني القرآن الكريم", "QuranEnc.com", "QuranEnc.com")}
LEAVE_OUT = {"uzbek_moyassar": "translation of At-Tafsir Al-Muyassar: a tafsir whose credit is not QuranEnc's",
             "english_waleed": "the site itself marks it as in progress",
             "lingala_zakaria": "held back: 26:87 has a page heading in place of the translation",
             "bengali_zakaria": "held back: very large, with markup, and 18:32 has a heading in place of the translation"}
# Defaults chosen by hand: the established, more revised translation instead of a new or faulty one.
PREFER = {"kn": "kannada_hamza", "zh": "chinese_suliman", "id": "indonesian_sabiq", "ur": "urdu_junagarhi"}
# Names of languages (labels only) where the site's English spelling is not the usual one, or its native name is missing.
ENGLISH = {"ca": "Catalan", "gu": "Gujarati", "lg": "Luganda", "ak": "Akan", "nqo": "N'Ko", "ku": "Kurdish (Sorani)",
           "kmr": "Kurdish (Kurmanji)", "prs": "Dari", "ny": "Chichewa"}
NATIVE = {"nqo": "ߒߞߏ"}
PUBLISHER = {"indonesian_complex": "Indonesian Ministry of Religious Affairs", "chinese_suliman_modern": "Muhammad Sulayman",
             "tamil_omar_brief": "Omar Sharif", "spanish_montada_latin": "Noor International Center",
             "bulgarian_translation": "QuranEnc.com", "nepali_yaseer": "Islamic Content Service Association in Languages",
             "iranun_sarro": "Shaykh Abdulaziz Gru Alam Saro Mentang"}


def get(url, path, missing_ok=False):
    """The bytes of url, from the disk when it was read before. None when the site says 404 and missing_ok."""
    if os.path.exists(path):
        return open(path, "rb").read()
    if OFFLINE:
        raise SystemExit("not in the cache: " + url)
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": AGENT})
            with urllib.request.urlopen(req, timeout=90) as r:
                data = r.read()
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path + ".part", "wb") as f:
                f.write(data)
            os.replace(path + ".part", path)
            time.sleep(0.25)
            return data
        except urllib.error.HTTPError as e:
            if e.code == 404 and missing_ok:
                return None
            error = e
        except OSError as e:
            error = e
        if attempt < 3:
            time.sleep(4 * 3 ** attempt)
    raise RuntimeError(f"{url}: {error}")


def catalogue():
    site = os.path.join(CACHE, "site")
    for name in ("list.json", "home_en.html"):          # the catalogue is always read afresh
        if not OFFLINE and os.path.exists(os.path.join(site, name)):
            os.replace(os.path.join(site, name), os.path.join(site, name + ".old"))
    listed = {x["key"]: x for x in json.loads(get(SITE + "/api/v1/translations/list", os.path.join(site, "list.json")))["translations"]}
    page = get(SITE + "/en/home", os.path.join(site, "home_en.html")).decode()
    data = json.loads(re.search(r'<script type="application/json" id="qe-data">(.*?)</script>', page, re.S)[1])
    names = {x["code"]: x["name"] for x in data["langDialog"]["languages"]}
    groups = {i["key"]: g["key"] for g in data["homeIndex"]["tafsirs"] for l in g["langs"] for i in l["items"]}
    rows = []
    for lang in data["homeIndex"]["translations"]:
        code = lang["key"]
        english, _, native = lang["name"].replace("\u2060", "").partition(" - ")
        for i in lang["items"]:
            a = listed.get(i["key"], {})
            day = datetime.datetime.strptime(i["date"], "%d/%m/%Y").replace(tzinfo=datetime.timezone.utc)
            version = i["version"].lstrip("Vv")
            if a and a["version"] != version:
                print(f"NOTE {i['key']}: home page says {version}, API list says {a['version']}")
            rows.append({"key": i["key"], "language": code, "native": NATIVE.get(code) or native or names.get(code) or english,
                         "english": ENGLISH.get(code) or english[:1].upper() + english[1:], "title": i["title"], "description": i["desc"],
                         "version": version, "date": day.strftime("%Y-%m-%d"),
                         "lastUpdate": a.get("last_update") or int(day.timestamp()), "direction": a.get("direction"),
                         **by_complex(i["title"], i["desc"]), "inApiList": bool(a), "csv": a.get("csv_url") or None, "sqlite": a.get("database_url") or None, "tafsirGroup": groups.get(i["key"])})
    keys = {r["key"] for r in rows}
    links = set(re.findall(r"/browse/([A-Za-z0-9_]+)", page))
    if (links | set(listed)) - keys:
        print("NOTE keys outside the catalogue:", sorted((links | set(listed)) - keys))
    return rows


def by_complex(title, description):
    """Whether QuranEnc's own words say that the King Fahd Complex issued, printed or revised it, with the sentence."""
    said = [x.strip() for x in re.split(r"(?<=[.;])\s+", title + ". " + description) if re.search(r"(?i)fahd|فهد", x)]
    if said:
        return {"complex": True, "complexSentence": " ".join(said)}
    hint = re.search(r"(?i)complex|مجمع", title + " " + description)       # "The Complex", without saying which one
    return {"complex": False, **({"complexUnsure": title + " | " + description} if hint else {})}


def publisher(r):
    if r["key"] in PUBLISHER:
        return PUBLISHER[r["key"]]
    if re.match(r"(Translated by the team of (the )?Rowwad)", r["description"]):
        return "Rowwad Translation Center"
    name = r["title"].partition(" - ")[2] or r["title"]
    name = re.sub(r"^issued by ", "", name).replace("Rowad Translation Center", "Rowwad Translation Center")
    return name[:1].upper() + name[1:]


def is_rowwad(r):
    return r["key"].endswith("_rwwad") or bool(re.search(r"Row+ad Translation", r["title"]))


def folder(r):
    return os.path.join(CACHE, "text", f"{r['key']}-{r['version']}-{r['date']}")


def api_sura(r, n):
    raw = get(f"{SITE}/api/v1/translation/sura/{r['key']}/{n}", os.path.join(folder(r), "api", f"{n:03}.json"), missing_ok=True)
    return [] if raw is None else [(int(x["sura"]), int(x["aya"]), x["translation"] or "", x["footnotes"] or "") for x in json.loads(raw)["result"]]


def by_api(r):
    return [row for n in range(1, 115) for row in api_sura(r, n)]


def spaces(row):
    """A verse as the site's files write it: no repeated spaces, none at the ends. Everything else must be the same."""
    return tuple(re.sub(r"[^\S\n]+", " ", x).strip() if isinstance(x, str) else x for x in row)


def by_csv(r):
    """The rows of the site's CSV, or None with the reason when it is not surely the same text as the API's."""
    text = get(r["csv"], os.path.join(folder(r), "file.csv")).decode("utf-8-sig")
    rows = list(csv.reader(io.StringIO(text, newline=""), strict=True))
    head = rows[0][0] if rows and rows[0] else ""
    if f"Translation ID: {r['key']}\n" not in head.replace("\r", "") or f"(v{r['version']}-csv" not in head:
        return None, "the CSV header has another key or version"
    start = next(i for i, x in enumerate(rows) if x[:3] == ["id", "sura", "aya"]) + 1
    got = [(int(x[1]), int(x[2]), x[3], x[4]) for x in rows[start:] if x]
    # The CSV proves the version, but it doubles every backslash; the site's sqlite file has no such fault, so the text is taken from it.
    with zipfile.ZipFile(io.BytesIO(get(r["sqlite"], os.path.join(folder(r), "file.zip")))) as z:
        base = sqlite3.connect(":memory:")
        base.deserialize(z.read(next(n for n in z.namelist() if n.endswith(".sqlite"))))
    data = [(s, a, t or "", f or "") for s, a, t, f in base.execute("select sura, aya, translation, footnotes from translations order by sura, aya")]
    if [spaces(x) for x in data] != [spaces(tuple(v.replace("\\\\", "\\") if isinstance(v, str) else v for v in x)) for x in got]:
        return None, "the CSV and the sqlite file differ"
    got = data
    sample = [1] + sorted(random.Random(r["key"]).sample(range(2, 115), 5))
    for n in sample:
        if [spaces(x) for x in api_sura(r, n)] != [spaces(x) for x in got if x[0] == n]:
            return None, f"the site files and the API differ in sura {n}"
    return got, "site files (sqlite, equal to the CSV of this version); suras " + ", ".join(map(str, sample)) + " compared with the API"


class Passages(HTMLParser):
    """The cards of a browse page of As-Sa'di: [[first, last, [[verse or None, text], ...]], ...] and the line above them."""
    VOID = {"br", "img", "input", "meta", "link", "hr", "path", "source", "wbr"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.cards, self.where, self.depth, self.end, self.to, self.unknown = [], "", 0, None, None, set()

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        cls = (a.get("class") or "").split()
        if tag == "br":
            if self.to:
                self.write("\n")
            return
        if self.to and tag not in ("span", "div"):
            self.unknown.add(tag)
        if tag in self.VOID:
            return
        self.depth += 1
        if tag == "article" and "tfs__card" in cls:
            self.cards.append([int(a["data-from"]), int(a["data-to"]), []])
        elif "tfs__item" in cls:
            self.cards[-1][2].append([int(a["data-aya"]) if "data-aya" in a else None, ""])
        elif "tfs__text" in cls:
            self.to, self.end = "text", self.depth
        elif "tfs__where" in cls:
            self.to, self.end = "where", self.depth

    def handle_endtag(self, tag):
        if tag in self.VOID:
            return
        if self.to and self.depth == self.end:
            self.to = None
        self.depth -= 1

    def write(self, s):
        if self.to == "text":
            self.cards[-1][2][-1][1] += s
        elif self.to == "where":
            self.where += s

    def handle_data(self, s):
        if self.to:                      # a line end in the page's source is not text: the site writes "<br>\n"
            self.write(re.sub(r"[\r\n]+", lambda m: "" if self.last_is_break() else " ", s) if "\n" in s or "\r" in s else s)

    def last_is_break(self):
        t = self.where if self.to == "where" else self.cards[-1][2][-1][1]
        return t.endswith("\n")


def by_pages(r):
    rows, passages, notes = [], [], []
    for n in range(1, 115):
        p = Passages()
        p.feed(get(f"{SITE}/en/browse/{r['key']}/{n}", os.path.join(folder(r), "browse", f"{n:03}.html")).decode())
        p.close()
        if p.unknown:
            raise SystemExit(f"{r['key']} sura {n}: unexpected tags {p.unknown}")
        texts = {}
        for first, last, items in p.cards:
            if last == 0:                # what the book has between two suras: the basmala or the title of a volume
                p.where = "\n".join(filter(None, [p.where] + [t for _, t in items]))
                continue
            waiting, before = [], None
            for verse, text in items:
                if verse is None:
                    if before is None:
                        waiting.append(text)
                    else:
                        texts[before].append(text)
                else:
                    if not first <= verse <= last:       # the site puts a few first lines of a passage in the one before it
                        print(f"NOTE {r['key']} {n}:{verse} also has text in the passage {first}-{last}")
                    texts.setdefault(verse, []).extend(waiting + [text])
                    waiting, before = [], verse
            if waiting:                  # a passage that has only a general remark: it goes to the passage's first verse
                texts.setdefault(first, []).extend(waiting)
        rows += [(n, a, "\n".join(texts.get(a, [])), "") for a in range(1, VERSES[n - 1] + 1)]
        if set(texts) - set(range(1, VERSES[n - 1] + 1)):
            raise SystemExit(f"{r['key']} sura {n}: verses that do not exist")
        passages.append([[c[0], c[1]] for c in p.cards if c[1]])
        notes.append(p.where)
    return rows, {"passages": passages, "suraNotes": notes}


def shape_errors(rows):
    want = [(s + 1, a) for s, n in enumerate(VERSES) for a in range(1, n + 1)]
    have = [(x[0], x[1]) for x in rows]
    if have == want:
        return ""
    missing = sorted(set(want) - set(have))
    return f"{len(rows)} verses, {len({x[0] for x in rows})} suras, {len(missing)} missing" + (", wrong order or repeats" if not missing else "")


def strong_direction(rows):
    import unicodedata
    count = {"L": 0, "R": 0}
    for x in rows[:600]:
        for c in x[2]:
            b = unicodedata.bidirectional(c)
            count["L" if b == "L" else "R" if b in ("R", "AL") else "L"] += b in ("L", "R", "AL")
    return "rtl" if count["R"] > count["L"] else "ltr"


def load_index(name):
    path = os.path.join(OUT, name)
    return {x["id"]: x for x in json.load(open(path, encoding="utf-8"))} if os.path.exists(path) else {}


def plain(text):
    """The text without the site's HTML: only <br>, <b> and &nbsp; are known; anything else is found by check()."""
    return re.sub(r"</?b>", "", re.sub(r"<br ?/?>", "\n", text)).replace("&nbsp;", " ")


def write_item(r, rows, how, kind, extra):
    title, pub, source = TAFSIRS[r["key"]] if kind == "tafsirs" else (r["title"], publisher(r), "QuranEnc.com")
    url = f"{SITE}/{'ar' if kind == 'tafsirs' else 'en'}/browse/{r['key']}"
    suras = [[] for _ in VERSES]
    marked = False
    for s, _, text, foot in rows:
        marked = marked or plain(text) != text or plain(foot) != foot
        text, foot = plain(text), plain(foot)
        suras[s - 1].append([text, foot] if foot else [text])
    first = min(os.path.getmtime(os.path.join(d, f)) for d, _, fs in os.walk(folder(r)) for f in fs)
    where = (f"{SITE}/en/browse/{r['key']}/{{1..114}}" if extra else r["sqlite"] if how.startswith("site files") else
             f"{SITE}/api/v1/translation/sura/{r['key']}/{{1..114}}")
    body = {"key": r["key"], "language": r["language"], "title": title, "version": r["version"], "lastUpdate": r["lastUpdate"],
            "downloaded": datetime.datetime.fromtimestamp(first, datetime.timezone.utc).strftime("%Y-%m-%d"),
            "publisher": pub, "source": source, "url": url,
            "note": f"Exact text of {where}. Each verse is [translation] or [translation, footnotes]. "
                    + ("HTML <br> became a line break, &nbsp; a space, and <b> tags were dropped; no word was changed. " if marked else "")
                    + "Do not edit.", **extra, "suras": suras}
    raw = json.dumps(body, ensure_ascii=False, separators=(",", ":")).encode()
    file = f"{kind}/{r['key']}-{r['version']}.json.gz"
    path = os.path.join(OUT, file)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = open(path, "rb").read() if os.path.exists(path) else b""
    if not data or gzip.decompress(data) != raw:       # the same text keeps the same file, whatever zlib made it
        data = gzip.compress(raw, 9, mtime=0)
        open(path, "wb").write(data)
    return {"id": r["key"], "language": r["language"], "native": r["native"], "english": r["english"], "dir": r["direction"], "title": title,
            "version": r["version"], "lastUpdate": r["lastUpdate"], "publisher": pub, "source": source, "url": url, "file": file,
            "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "default": False}


def check():
    """Reads the finished files again, as an app would. Returns the list of problems."""
    bad = []
    for name in ("index-meanings.json", "index-tafsirs.json"):
        items = json.load(open(os.path.join(OUT, name), encoding="utf-8"))
        for i in items:
            data = open(os.path.join(OUT, i["file"]), "rb").read()
            d = json.loads(gzip.decompress(data))
            if data[:8] != b"\x1f\x8b\x08\0\0\0\0\0":
                bad.append(i["id"] + ": gzip header is not the plain 10 bytes")
            if len(data) != i["bytes"] or hashlib.sha256(data).hexdigest() != i["sha256"]:
                bad.append(i["id"] + ": bytes or sha256 differ")
            if [len(s) for s in d["suras"]] != VERSES:
                bad.append(i["id"] + ": suras or verses are not 114 / 6236")
            if any(d[k] != i[j] for k, j in (("key", "id"), ("version", "version"), ("lastUpdate", "lastUpdate"), ("language", "language"))):
                bad.append(i["id"] + ": the file and the index disagree")
            if any(not 1 <= len(v) <= 2 or not all(isinstance(t, str) for t in v) or (len(v) == 2 and not v[1]) for s in d["suras"] for v in s):
                bad.append(i["id"] + ": a verse has a wrong shape")
            if any(re.search(r"<[a-zA-Z/][^>]*>|&(#\d+|[a-zA-Z]+);", t) for s in d["suras"] for v in s for t in v):
                bad.append(i["id"] + ": HTML in the text")
            empty = [f"{s + 1}:{a + 1}" for s, x in enumerate(d["suras"]) for a, v in enumerate(x) if not v[0].strip()]
            if empty and "passages" not in d:
                bad.append(f"{i['id']}: {len(empty)} empty verses {empty[:12]}")
        for lang in {i["language"] for i in items}:
            if sum(i["default"] for i in items if i["language"] == lang) != 1:
                bad.append(f"{lang}: not exactly one default in {name}")
        on_disk = {f"{name[6:-5]}/{f}" for f in os.listdir(os.path.join(OUT, name[6:-5]))}
        if on_disk != {i["file"] for i in items}:
            bad.append(f"{name}: files that are not in the index: {sorted(on_disk - {i['file'] for i in items})}")
    print("CHECK:", "all files are right" if not bad else "\n  ".join(["PROBLEMS"] + bad))
    return bad


def main():
    if CHECK:
        sys.exit(1 if check() else 0)
    before = {**load_index("index-meanings.json"), **load_index("index-tafsirs.json")}
    cat = catalogue()
    for r in cat:
        r["decision"] = ("tafsir" if r["key"] in TAFSIRS else
                         "left out: an Arabic book that the permission does not name" if r["language"] == "ar" else
                         f"left out: translation of the tafsir {r['tafsirGroup']}" if r["tafsirGroup"] else
                         "left out: " + LEAVE_OUT[r["key"]] if r["key"] in LEAVE_OUT else "meanings")
    chosen = [r for r in cat if r["decision"] in ("tafsir", "meanings")]
    if not OFFLINE:                                     # fill the cache, 4 requests at once
        jobs = []
        for r in chosen:
            if r["key"] == "arabic_saadi":
                jobs += [(f"{SITE}/en/browse/{r['key']}/{n}", os.path.join(folder(r), "browse", f"{n:03}.html"), False) for n in range(1, 115)]
            elif not r["csv"]:
                jobs += [(f"{SITE}/api/v1/translation/sura/{r['key']}/{n}", os.path.join(folder(r), "api", f"{n:03}.json"), True) for n in range(1, 115)]
            else:
                jobs += [(r["csv"], os.path.join(folder(r), "file.csv"), False), (r["sqlite"], os.path.join(folder(r), "file.zip"), False)]
        jobs = [j for j in jobs if not os.path.exists(j[1])]
        print(f"{len(jobs)} answers to fetch", flush=True)
        with ThreadPoolExecutor(4) as pool:
            for n, _ in enumerate(pool.map(lambda j: get(*j), jobs), 1):
                if n % 250 == 0:
                    print(f"  {n}/{len(jobs)}", flush=True)
    index = {"meanings": [], "tafsirs": []}
    for r in chosen:
        extra, how = {}, "API, sura by sura"
        if r["key"] == "arabic_saadi":
            rows, extra = by_pages(r)
            how = "browse pages"
        else:
            rows = None
            if r["csv"]:
                rows, how = by_csv(r)
                if rows is None:
                    print(f"NOTE {r['key']}: {how}; taking the API")
                    how = f"API, sura by sura ({how})"
            rows = rows or by_api(r)
        wrong = shape_errors(rows)
        empty = [f"{x[0]}:{x[1]}" for x in rows if not x[2].strip()]
        r["how"], r["empty"] = how, empty[:300]
        if not wrong and empty and not extra:
            wrong = f"{len(empty)} empty verses"
        if wrong:
            r["decision"] = "left out: incomplete: " + wrong
            print(f"LEFT OUT {r['key']}: {wrong} {empty[:12]}")
            continue
        guess = strong_direction(rows)
        if r["direction"] and r["direction"] != guess:
            print(f"NOTE {r['key']}: the API says {r['direction']}, the letters say {guess}")
        r["direction"] = r["direction"] or guess
        kind = "tafsirs" if r["decision"] == "tafsir" else "meanings"
        index[kind].append((r, write_item(r, rows, how, kind, extra)))
    for lang in {r["language"] for r, _ in index["meanings"]}:
        best = max((x for x in index["meanings"] if x[0]["language"] == lang), key=lambda x: (x[0]["key"] == PREFER.get(lang), is_rowwad(x[0]), x[0]["lastUpdate"]))
        best[1]["default"] = True
        if lang in PREFER and best[1]["id"] != PREFER[lang]:
            print(f"NOTE {lang}: the preferred {PREFER[lang]} is not available; now {best[1]['id']}")
    for r, item in index["tafsirs"]:
        item["default"] = r["key"] == "arabic_moyassar"
    items = {k: [i for _, i in v] for k, v in index.items()}
    for kind, v in items.items():
        json.dump(v, open(os.path.join(OUT, f"index-{kind}.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        for f in os.listdir(os.path.join(OUT, kind)):   # files of older versions
            if f"{kind}/{f}" not in {i["file"] for i in v}:
                os.remove(os.path.join(OUT, kind, f))
    json.dump(cat, open(os.path.join(OUT, "catalogue.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    now = {i["id"]: i for v in items.values() for i in v}
    print("\nCHANGES since the last run:")
    lines = [f"  new      {k} {i['version']}" for k, i in now.items() if k not in before]
    lines += [f"  gone     {k} {i['version']}" for k, i in before.items() if k not in now]
    lines += [f"  version  {k} {before[k]['version']} -> {i['version']}" for k, i in now.items() if k in before and before[k]["version"] != i["version"]]
    lines += [f"  text     {k} {i['version']}: same version, another file" for k, i in now.items()
              if k in before and before[k]["version"] == i["version"] and before[k]["sha256"] != i["sha256"]]
    lines += [f"  default  {i['language']}: now {k}" for k, i in now.items() if k in before and i["default"] and not before[k]["default"]]
    print("\n".join(lines) or "  none")
    sizes = sorted(i["bytes"] for i in now.values())
    print(f"\n{len(cat)} keys on the site; {len(items['meanings'])} meanings in {len({i['language'] for i in items['meanings']})} languages, "
          f"{len(items['tafsirs'])} tafsirs; {sum(sizes)} bytes, largest {sizes[-1]}, median {sizes[len(sizes) // 2]}")
    sys.exit(1 if check() else 0)


if __name__ == "__main__":
    main()
