#!/usr/bin/env python3
from pathlib import Path
p=Path(__file__).resolve().parent.parent
bad=[str(x) for x in p.rglob('*.sqlite') if not x.name.startswith('test_')]
assert not bad, f'Unexpected Quran database bundled without verified rights: {bad}'
print('PASS: no uncleared Quran database bundled')
