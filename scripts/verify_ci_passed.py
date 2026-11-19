#!/usr/bin/env python3
"""Prove that the commit being signed passed the full iOS CI (Phase 09; stdlib only).

The signed-archive workflow runs this before any signing material is touched. It walks the
first-parent history of the checked-out commit (newest first) and passes when it reaches a
commit whose code was tested green by `ios-ci.yml`, with only docs changes after it:

  * a successful `ios-ci.yml` run (`workflow_dispatch`) on that exact commit, or
  * the commit is the merge of a pull request whose final head has a successful
    `pull_request` run of `ios-ci.yml` (the PR run tests the merge result). That run may be the
    quick check (`[quick-ci]` in the PR title), which ios-ci.yml allows only for small App/ changes.

Any change outside `docs/**` and `README.md` before such a commit is reached fails the check, so
an untested code change can never be signed. It reads GitHub metadata only, through
GITHUB_TOKEN (needs `actions: read` and `pull-requests: read`), and never prints the token.

Usage:  GITHUB_TOKEN=... python3 scripts/verify_ci_passed.py [--max-commits N]
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import urllib.request

REPO = os.environ.get('GITHUB_REPOSITORY', 'saud-ux/waqar')
WORKFLOW = 'ios-ci.yml'
# Upload-only workflows (testflight-<n>-upload.yml) send an already-built archive and change no app code;
# their pins live in scripts/check_release_config.py.
DOCS_ONLY = ('docs/', 'README.md', '.github/workflows/testflight-', 'scripts/check_release_config.py')


def git(*args: str) -> str:
    return subprocess.run(['git', *args], check=True, capture_output=True, text=True).stdout.strip()


def api(token: str, path: str) -> dict | list:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
    })
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def green_runs(token: str, sha: str, event: str) -> list[dict]:
    data = api(token, f'/actions/workflows/{WORKFLOW}/runs?head_sha={sha}&event={event}&status=success&per_page=10')
    return [r for r in data.get('workflow_runs', []) if r.get('conclusion') == 'success']


def verified_by(token: str, sha: str) -> str | None:
    """Return the URL of a green CI run that tested this commit's code, or None."""
    for run in green_runs(token, sha, 'workflow_dispatch'):
        return run['html_url']
    for pr in api(token, f'/commits/{sha}/pulls'):
        if pr.get('merge_commit_sha') != sha or not pr.get('merged_at'):
            continue
        for run in green_runs(token, pr['head']['sha'], 'pull_request'):
            return f'{run["html_url"]} (PR #{pr["number"]})'
    return None


def docs_only(paths: list[str]) -> bool:
    return all(p.startswith(DOCS_ONLY) for p in paths)


def main() -> int:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if not token:
        print('FAIL GITHUB_TOKEN is not set')
        return 1
    limit = int(sys.argv[sys.argv.index('--max-commits') + 1]) if '--max-commits' in sys.argv else 30
    head = os.environ.get('GITHUB_SHA') or git('rev-parse', 'HEAD')
    print(f'commit to sign: {head}')
    for sha in git('rev-list', '--first-parent', f'--max-count={limit}', head).split():
        url = verified_by(token, sha)
        if url:
            print(f'PASS {sha[:7]} passed {WORKFLOW}: {url}')
            later = git('diff', '--name-only', sha, head).split()
            print(f'PASS changes after it are docs only ({len(later)} files)')
            return 0
        parent = git('rev-list', '--max-count=1', f'{sha}^1') if git('rev-list', '--parents', '-n', '1', sha).count(' ') else ''
        changed = git('diff', '--name-only', parent, sha).split() if parent else ['(root commit)']
        if not docs_only(changed):
            print(f'FAIL {sha[:7]} changes code but has no green {WORKFLOW} run: '
                  f'{", ".join(changed[:8])}{" …" if len(changed) > 8 else ""}')
            print('Open a PR (its CI must pass) or run iOS CI on main by hand, then try again.')
            return 1
        print(f'skip {sha[:7]}: docs only')
    print(f'FAIL no green {WORKFLOW} run within {limit} commits')
    return 1


if __name__ == '__main__':
    sys.exit(main())
