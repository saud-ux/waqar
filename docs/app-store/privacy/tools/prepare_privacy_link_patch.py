#!/usr/bin/env python3
"""Turn in-app/privacy-link.patch.template into a concrete patch, ONLY for a verified live privacy-policy URL.

    python -X utf8 docs/app-store/privacy/tools/prepare_privacy_link_patch.py https://<owner>.github.io/waqar-privacy/

Checks before writing in-app/privacy-link.patch:
  * HTTPS, no credentials, query or fragment;
  * the page answers 200 over HTTPS and is the WAQAR policy (title), with no owner placeholders and no scripts.
It never applies, commits or pushes the patch: that is a separate step that needs the owner's approval
(target branch: phase-08, then macOS CI).
"""
import re
import shutil
import ssl
import subprocess
import sys
import urllib.request
from pathlib import Path
from urllib.parse import urlsplit

HERE = Path(__file__).resolve().parent
TEMPLATE = HERE.parent / "in-app" / "privacy-link.patch.template"
OUTPUT = HERE.parent / "in-app" / "privacy-link.patch"
TOKEN = "__VERIFIED_PRIVACY_POLICY_URL__"
TITLE = "<title>سياسة الخصوصية — وقار</title>"


def fetch(url: str):
    """(status, final URL, body). Python's TLS store is unreliable on some Windows setups, so fall back to curl."""
    try:
        request = urllib.request.Request(url, headers={"User-Agent": "waqar-privacy-check"})
        with urllib.request.urlopen(request, timeout=20, context=ssl.create_default_context()) as response:
            return response.status, response.geturl(), response.read().decode("utf-8", errors="replace")
    except Exception as first:  # noqa: BLE001
        if not shutil.which("curl"):
            raise first
        marker = "\n__WAQAR_STATUS__"
        result = subprocess.run(["curl", "-sSL", "--proto", "=https", "--max-time", "20",
                                 "-w", marker + "%{http_code} %{url_effective}", url],
                                capture_output=True, timeout=30)
        if result.returncode != 0:
            raise RuntimeError(f"{first}; curl: {result.stderr.decode(errors='replace').strip()}")
        body, _, tail = result.stdout.decode("utf-8", errors="replace").rpartition(marker)
        code, _, final = tail.partition(" ")
        return int(code), final.strip(), body


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    url = sys.argv[1].strip()
    parts = urlsplit(url)
    if parts.scheme != "https" or not parts.hostname or parts.username or parts.password or parts.query or parts.fragment:
        print(f"FAIL not a clean https URL: {url}")
        return 1
    if any(c in url for c in '"\\ \n'):
        print("FAIL URL contains characters that cannot go into a Swift string literal")
        return 1
    try:
        status, final, page = fetch(url)
    except Exception as error:  # noqa: BLE001 - report any network/TLS failure plainly
        print(f"FAIL could not load {url}: {error}")
        return 1
    checks = {
        "HTTP 200": status == 200,
        "still HTTPS after redirects": final.startswith("https://"),
        "WAQAR policy title": TITLE in page,
        "no owner placeholders": "[[" not in page,
        "no scripts": not re.search(r"<script", page, re.I),
    }
    for name, ok in checks.items():
        print(("PASS " if ok else "FAIL ") + name)
    if not all(checks.values()):
        return 1
    template = TEMPLATE.read_text(encoding="utf-8")
    if template.count(TOKEN) != 1:
        print("FAIL template must contain the URL token exactly once")
        return 1
    OUTPUT.write_text(template.replace(TOKEN, url), encoding="utf-8", newline="\n")
    print(f"wrote {OUTPUT.name} for {url}. Not applied, committed or pushed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
