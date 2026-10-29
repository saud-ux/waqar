#!/usr/bin/env python3
"""WAQAR Phase 06: compare Umm al-Qura calculations with the OFFICIAL KACST timetables.

    python -X utf8 progressive/phase-07/tools/compare_umq_reference.py

Reads the reference CSV produced by fetch_umq_reference.py (official values only) and recomputes
each day with a line-by-line Python port of Adhan Swift 1.5.0 (the exact version the app pins):
SolarCoordinates, SolarTime, Astronomical (Meeus), the Umm al-Qura parameters (Fajr 18.5°, Isha =
Maghrib + 90 min), Shafi Asr, the default high-latitude rule, and nearest-minute rounding.

IMPORTANT: this port is a reproducible local cross-check because no Swift toolchain exists on the
Windows build machine. It is NOT the shipped code. The authoritative comparison is the iOS unit
test UmmAlQuraOfficialTimetableTests, which runs the app's real Adhan adapter on macOS CI.

Outputs docs/content/PRAYER_TIMETABLE_COMPARISON.md and .json.
"""
import csv
import datetime as dt
import json
import math
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CSV_IN = ROOT / "progressive/phase-08/WaqarXcodeStarter/AppTests/Fixtures/umq_kacst_reference_2026.csv"
MD_OUT = ROOT / "docs/content/PRAYER_TIMETABLE_COMPARISON.md"
JSON_OUT = ROOT / "docs/content/PRAYER_TIMETABLE_COMPARISON.json"
PRAYERS = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
TOLERANCE = 1  # minutes; official values are whole minutes, Adhan rounds to the nearest minute


# ---- Adhan Swift 1.5.0 port (Sources/Astronomy, Sources/Units/Angle.swift) ----
def norm(v, m):
    return v - m * math.floor(v / m)


def unwind(d):
    return norm(d, 360)


def quadrant_shift(d):
    if -180 <= d <= 180:
        return d
    return d - 360 * round_half_away(d / 360)


def round_half_away(x):
    return math.floor(x + 0.5) if x >= 0 else -math.floor(-x + 0.5)


rad, deg = math.radians, math.degrees


def mean_solar_longitude(T): return unwind(280.4664567 + 36000.76983 * T + 0.0003032 * T ** 2)
def mean_lunar_longitude(T): return unwind(218.3165 + 481267.8813 * T)
def ascending_node(T): return unwind(125.04452 - 1934.136261 * T + 0.0020708 * T ** 2 + T ** 3 / 450000)
def mean_solar_anomaly(T): return unwind(357.52911 + 35999.05029 * T - 0.0001537 * T ** 2)


def equation_of_center(T, M):
    m = rad(M)
    return ((1.914602 - 0.004817 * T - 0.000014 * T ** 2) * math.sin(m)
            + (0.019993 - 0.000101 * T) * math.sin(2 * m) + 0.000289 * math.sin(3 * m))


def apparent_solar_longitude(T, L0):
    lon = L0 + equation_of_center(T, mean_solar_anomaly(T))
    omega = 125.04 - 1934.136 * T
    return unwind(lon - 0.00569 - 0.00478 * math.sin(rad(omega)))


def mean_obliquity(T): return 23.439291 - 0.013004167 * T - 0.0000001639 * T ** 2 + 0.0000005036 * T ** 3
def apparent_obliquity(T, e0): return e0 + 0.00256 * math.cos(rad(125.04 - 1934.136 * T))


def mean_sidereal(T):
    JD = T * 36525 + 2451545.0
    return unwind(280.46061837 + 360.98564736629 * (JD - 2451545) + 0.000387933 * T ** 2 - T ** 3 / 38710000)


def nutation_longitude(L0, Lp, O):
    return (-17.2 / 3600) * math.sin(rad(O)) - (1.32 / 3600) * math.sin(2 * rad(L0)) \
        - (0.23 / 3600) * math.sin(2 * rad(Lp)) + (0.21 / 3600) * math.sin(2 * rad(O))


def nutation_obliquity(L0, Lp, O):
    return (9.2 / 3600) * math.cos(rad(O)) + (0.57 / 3600) * math.cos(2 * rad(L0)) \
        + (0.10 / 3600) * math.cos(2 * rad(Lp)) - (0.09 / 3600) * math.cos(2 * rad(O))


def solar_coordinates(jd):
    T = (jd - 2451545.0) / 36525
    L0, Lp, O = mean_solar_longitude(T), mean_lunar_longitude(T), ascending_node(T)
    lam = rad(apparent_solar_longitude(T, L0))
    theta0 = mean_sidereal(T)
    dpsi, deps = nutation_longitude(L0, Lp, O), nutation_obliquity(L0, Lp, O)
    e0 = mean_obliquity(T)
    eapp = rad(apparent_obliquity(T, e0))
    decl = deg(math.asin(math.sin(eapp) * math.sin(lam)))
    ra = unwind(deg(math.atan2(math.cos(eapp) * math.sin(lam), math.cos(lam))))
    sidereal = theta0 + ((dpsi * 3600) * math.cos(rad(e0 + deps))) / 3600
    return decl, ra, sidereal


def julian_day(y, m, d, hours=0.0):
    Y = y if m > 2 else y - 1
    M = m if m > 2 else m + 12
    D = d + hours / 24
    A = int(Y / 100)
    B = 2 - A + int(A / 4)
    return int(365.25 * (Y + 4716)) + int(30.6001 * (M + 1)) + D + B - 1524.5


def interpolate(y2, y1, y3, n):
    a, b = y2 - y1, y3 - y2
    return y2 + (n / 2) * (a + b + n * (b - a))


def interpolate_angles(y2, y1, y3, n):
    a, b = unwind(y2 - y1), unwind(y3 - y2)
    return y2 + (n / 2) * (a + b + n * (b - a))


def approximate_transit(L, theta0, a2):
    Lw = -L
    m0 = norm((a2 + Lw - theta0) / 360, 1)
    expected = norm((12.0 - L / 15.0) / 24.0, 1)
    if m0 - expected > 0.5:
        return m0 - 1.0
    if expected - m0 > 0.5:
        return m0 + 1.0
    return m0


def corrected_transit(m0, L, theta0, a2, a1, a3):
    Lw = -L
    th = unwind(theta0 + 360.985647 * m0)
    a = unwind(interpolate_angles(a2, a1, a3, m0))
    H = quadrant_shift(th - Lw - a)
    return (m0 + H / -360) * 24


def corrected_hour_angle(m0, h0, lat, lon, after, theta0, a2, a1, a3, d2, d1, d3):
    Lw = -lon
    t1 = math.sin(rad(h0)) - math.sin(rad(lat)) * math.sin(rad(d2))
    t2 = math.cos(rad(lat)) * math.cos(rad(d2))
    x = t1 / t2
    if not -1 <= x <= 1:
        return float("nan")
    H0 = deg(math.acos(x))
    m = m0 + H0 / 360 if after else m0 - H0 / 360
    th = unwind(theta0 + 360.985647 * m)
    a = unwind(interpolate_angles(a2, a1, a3, m))
    d = interpolate(d2, d1, d3, m)
    H = th - Lw - a
    h = deg(math.asin(math.sin(rad(lat)) * math.sin(rad(d)) + math.cos(rad(lat)) * math.cos(rad(d)) * math.cos(rad(H))))
    dm = (h - h0) / (360 * math.cos(rad(d)) * math.cos(rad(lat)) * math.sin(rad(H)))
    return (m + dm) * 24


def setting_hour(day, value):
    """DateComponents.settingHour: floor to h/m/s; nil when not a normal number."""
    if not math.isfinite(value) or value == 0:
        return None
    h = math.floor(value)
    mi = math.floor((value - h) * 60)
    s = math.floor((value - (h + mi / 60)) * 3600)
    return dt.datetime(day.year, day.month, day.day) + dt.timedelta(hours=h, minutes=mi, seconds=s)


class SolarTime:
    def __init__(self, day, lat, lon):
        jd = julian_day(day.year, day.month, day.day)
        self.day, self.lat, self.lon = day, lat, lon
        self.prev, self.solar, self.next = solar_coordinates(jd - 1), solar_coordinates(jd), solar_coordinates(jd + 1)
        d2, a2, th = self.solar
        self.m0 = approximate_transit(lon, th, a2)
        self.transit = setting_hour(day, corrected_transit(self.m0, lon, th, a2, self.prev[1], self.next[1]))
        self.sunrise = self.angle(-50.0 / 60.0, False)
        self.sunset = self.angle(-50.0 / 60.0, True)

    def angle(self, h0, after):
        d2, a2, th = self.solar
        hours = corrected_hour_angle(self.m0, h0, self.lat, self.lon, after, th, a2, self.prev[1], self.next[1],
                                     d2, self.prev[0], self.next[0])
        return setting_hour(self.day, hours)

    def afternoon(self, shadow):
        tangent = abs(self.lat - self.solar[0])
        inverse = shadow + math.tan(rad(tangent))
        return self.angle(deg(math.atan(1.0 / inverse)), True)


def rounded(t):
    """Date.roundedMinute(.nearest): minute + round(second / 60), seconds dropped."""
    return t.replace(second=0) + dt.timedelta(minutes=round_half_away(t.second / 60))


def precautionary(name, t):
    """WAQAR's Umm al-Qura rounding (Adhan `rounding = .none`, then rounded in the adapter):
    prayer entries round UP to the next whole minute (never announced early) and sunrise, the end
    of Fajr, rounds DOWN (never shown late). Matches the official tables' convention (see report)."""
    if name == "sunrise" or t.second == 0:
        return t.replace(second=0)
    return t.replace(second=0) + dt.timedelta(minutes=1)


def umm_al_qura(day, lat, lon, isha_extra_minutes=0, rounding="precautionary"):
    """PrayerTimes(…, CalculationMethod.ummAlQura.params); times are UTC."""
    st = SolarTime(day, lat, lon)
    tomorrow = SolarTime(day + dt.timedelta(days=1), lat, lon)
    if None in (st.transit, st.sunrise, st.sunset, tomorrow.sunrise):
        return None
    night = (tomorrow.sunrise - st.sunset).total_seconds()
    fajr = st.angle(-18.5, False)
    portion = 1 / 7 if lat > 48 else 1 / 2           # HighLatitudeRule.recommended
    safe_fajr = st.sunrise - dt.timedelta(seconds=portion * night)
    if fajr is None or fajr < safe_fajr:
        fajr = safe_fajr
    isha = st.sunset + dt.timedelta(minutes=90 + isha_extra_minutes)
    asr = st.afternoon(1.0)                            # Madhab.shafi
    if asr is None:
        return None
    raw = {"fajr": fajr, "sunrise": st.sunrise, "dhuhr": st.transit, "asr": asr, "maghrib": st.sunset, "isha": isha}
    if rounding == "nearest":                          # Adhan's default
        return {k: rounded(v) for k, v in raw.items()}
    return {k: precautionary(k, v) for k, v in raw.items()}


# ---- comparison ----
def minutes(hhmm):
    h, m = hhmm.split(":")
    return int(h) * 60 + int(m)


def compare(rows, rounding):
    results, diffs = [], defaultdict(Counter)
    worst = defaultdict(lambda: (0, None))
    for r in rows:
        day = dt.date.fromisoformat(r["date"])
        ramadan = r["hijri"].split("-")[1] == "09"
        calc = umm_al_qura(day, float(r["lat"]), float(r["lon"]), 30 if ramadan else 0, rounding)
        entry = {"city": r["city"], "date": r["date"], "hijri": r["hijri"], "ramadan": ramadan, "diff": {}}
        for p in PRAYERS:
            local = calc[p] + dt.timedelta(hours=3)
            got = local.hour * 60 + local.minute + (24 * 60 if local.date() > day else 0)
            d = got - minutes(r[p])
            entry["diff"][p] = d
            diffs[p][d] += 1
            if abs(d) > abs(worst[p][0]):
                worst[p] = (d, f"{r['city']} {r['date']}")
        results.append(entry)
    total = len(rows) * len(PRAYERS)
    within = sum(c for p in PRAYERS for d, c in diffs[p].items() if abs(d) <= TOLERANCE)
    exact = sum(diffs[p][0] for p in PRAYERS)
    over = [(e["city"], e["date"], p, e["diff"][p]) for e in results for p in PRAYERS if abs(e["diff"][p]) > TOLERANCE]
    ramadan_days = sum(1 for e in results if e["ramadan"])
    summary = {"rounding": rounding, "reference_days": len(rows), "comparisons": total, "exact": exact,
               "within_tolerance": within, "tolerance_minutes": TOLERANCE, "over_tolerance": len(over),
               "ramadan_days": ramadan_days,
               "distribution": {p: dict(sorted(diffs[p].items())) for p in PRAYERS},
               "worst": {p: {"minutes": worst[p][0], "where": worst[p][1]} for p in PRAYERS}}
    return summary, over


def main() -> int:
    rows = [r for r in csv.DictReader(line for line in CSV_IN.open(encoding="utf-8") if not line.startswith("#"))]
    waqar, over = compare(rows, "precautionary")
    library, _ = compare(rows, "nearest")
    JSON_OUT.write_text(json.dumps({"waqar_precautionary": waqar, "adhan_default_nearest": library,
                                    "over_tolerance": over}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    write_markdown(rows, waqar, over, library)
    print(json.dumps({"waqar": {k: waqar[k] for k in ("exact", "within_tolerance", "over_tolerance")},
                      "nearest": {k: library[k] for k in ("exact", "within_tolerance", "over_tolerance")},
                      "waqar_distribution": waqar["distribution"]}))
    return 0


def write_markdown(rows, s, over, nearest):
    cities = {}
    for r in rows:
        cities.setdefault(r["city"], (r["name_ar"], r["lat"], r["lon"]))
    L = ["# Umm al-Qura prayer times vs the official KACST timetables", "",
         "Generated by `progressive/phase-07/tools/compare_umq_reference.py`. Reference values come only from the",
         "official Umm al-Qura calendar service. The raw responses and SHA-256 checksums are in",
         "`progressive/phase-07/reference/umq_kacst/manifest.json` (fetched by `fetch_umq_reference.py`).", "",
         "> **What computed these numbers:** a line-by-line Python port of Adhan Swift 1.5.0, the version the app pins.",
         "> No Swift toolchain exists on the Windows build machine, so this is a reproducible **local cross-check, not the",
         "> shipped code**. The authoritative check is the iOS test `UmmAlQuraOfficialTimetableTests`, which runs the",
         "> app's real adapter against the same 976 reference days on macOS CI (**pending: Actions quota exhausted**).", "",
         "## Method", "",
         "- **Calculation:** Umm al-Qura. Fajr at 18.5°; Isha = Maghrib + 90 min, or + 120 min on days the official table",
         "  dates in Ramadan; Asr Shafi (shadow 1×); sunrise/sunset at −50′; times rounded to the nearest minute.",
         "- **Time zone:** UTC+3, Asia/Riyadh, no daylight saving.",
         f"- **Tolerance:** ±{s['tolerance_minutes']} minute. The official table and the calculation both round to whole minutes,",
         "  so a 1-minute difference can come from rounding alone.",
         "- **Coordinates:** the official site's own city coordinates (`cities.json`), so coordinate choice is not a source",
         "  of difference.", "",
         "| City | Arabic | Latitude | Longitude | Time zone |", "|---|---|---|---|---|"]
    for k, (ar, la, lo) in cities.items():
        L.append(f"| {k} | {ar} | {la} | {lo} | Asia/Riyadh (UTC+3) |")
    L += ["", "**Dates:**", "",
          "- January, March (Ramadan 1447 and Shawwal), June and September 2026, every day.",
          f"- {s['reference_days']} city-days in total, {s['ramadan_days']} of them in Ramadan.", "",
          "## Result (WAQAR: Umm al-Qura with precautionary rounding)", "",
          f"- **Comparisons:** {s['comparisons']} (6 times × {s['reference_days']} city-days).",
          f"- **Exact match:** {s['exact']} ({100 * s['exact'] / s['comparisons']:.1f}%).",
          f"- **Within ±{s['tolerance_minutes']} min:** {s['within_tolerance']} ({100 * s['within_tolerance'] / s['comparisons']:.2f}%).",
          f"- **Beyond tolerance:** {s['over_tolerance']}.", "",
          "| Time | Distribution (calculated − official, minutes: count) | Largest difference |", "|---|---|---|"]
    for p in PRAYERS:
        dist = ", ".join(f"{d:+d}: {c}" for d, c in s["distribution"][p].items())
        w = s["worst"][p]
        L.append(f"| {p} | {dist} | {w['minutes']:+d} ({w['where'] or '—'}) |")
    L += ["", "## Investigation: rounding convention", "",
          "Adhan's default rounds every time to the **nearest** minute. With that default the results were:",
          f"- {nearest['exact']} exact ({100 * nearest['exact'] / nearest['comparisons']:.1f}%);",
          f"- {nearest['within_tolerance']} within ±1 min;",
          f"- {nearest['over_tolerance']} beyond tolerance.", "",
          "The differences were one-sided: Dhuhr, Maghrib and Isha calculated 1 minute early, sunrise 1 minute late.",
          "That means the official tables round prayer **entries up** and **sunrise down**, a precaution: a prayer is never",
          "announced before it enters, and the end of Fajr is never shown late. The app now does the same for",
          "Umm al-Qura: Adhan with `rounding = .none`, then rounding in `WaqarAdhanSwiftAdapter`.", "",
          "This changes only how whole minutes are rounded. It does not change angles, the Isha interval or the astronomy.",
          "Fajr and Asr keep a symmetric ±1 minute spread, which points to small differences in the astronomical model,",
          "not in method.", "",
          "| Time | Adhan default (nearest) distribution |", "|---|---|"]
    for p in PRAYERS:
        L.append(f"| {p} | " + ", ".join(f"{d:+d}: {c}" for d, c in nearest["distribution"][p].items()) + " |")
    L += ["", "## Differences beyond tolerance", ""]
    if over:
        L += ["| City | Date | Time | Minutes |", "|---|---|---|---|"]
        L += [f"| {c} | {d} | {p} | {m:+d} |" for c, d, p, m in over[:200]]
    else:
        L.append("None.")
    L += ["", "## Notes", "",
          "- The app labels its times \"وفق طريقة أم القرى\" (by the Umm al-Qura method). It does not claim they are the official",
          "  table: small 1-minute differences remain possible.",
          "- **Ramadan Isha:** the official tables use Maghrib + 120 min in Ramadan (verified above). The app applies the",
          "  +30 min only when Umm al-Qura is the method AND iOS's Umm al-Qura calendar dates the day in Ramadan. The iOS",
          "  test checks that calendar against the official table's Hijri dates.", ""]
    MD_OUT.write_text("\n".join(L), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    sys.exit(main())
