"""KenshiShop 1.1.3 data recipe: one overnight window per AI goal.

Night goals were listed twice in one goal list, 0-6 and 23-24. In game the
night patrol worked 23:00-24:00 and stood idle from midnight to 06:00
(KenshiLua.log 2026-12-09: 12101 tasks 36/141 at 23:00, task 0 from 00:00).
Vanilla never lists a goal twice in one list and writes an overnight window as
one entry whose start is after its end ('slave worker day guard' 3105: 23-6,
'night shifts' 3105: 22-10). Each such pair becomes one 23-6 entry.

Run from the repository root:  python Development/build_1_1_3_night.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
# Active: 12101 night patrol, 10001 trader 06-23, 11703 Bim. Legacy packages
# that old saves can still hold: 8501, 8601, 8701, 9001, 11001, 11901.
PACKAGES = {f'{n}-KenshiShop.mod'.encode() for n in
            (12101, 10001, 11703, 8501, 8601, 8701, 9001, 11001, 11901)}


def merge(refs):
    by_goal = {}
    for i, ref in enumerate(refs):
        by_goal.setdefault(ref[0], []).append(i)
    drop, merged = set(), 0
    out = list(refs)
    for goal, idx in by_goal.items():
        if len(idx) != 2:
            continue
        a, b = refs[idx[0]], refs[idx[1]]
        windows = sorted([(a[1], a[2]), (b[1], b[2])])
        if windows != [(0, 6), (23, 24)] or a[3] != b[3]:
            continue
        out[idx[0]] = (goal, 23, 6, a[3])
        drop.add(idx[1])
        merged += 1
    return [r for i, r in enumerate(out) if i not in drop], merged


def apply(mod):
    total, seen = 0, set()
    for rec in mod['records']:
        if rec['strid'] not in PACKAGES:
            continue
        seen.add(rec['strid'])
        extra = []
        for category, refs in rec['extra']:
            if b'Goals' in category:
                refs, n = merge(refs)
                total += n
            extra.append((category, refs))
        rec['extra'] = extra
    assert seen == PACKAGES, sorted(PACKAGES - seen)
    return total


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    merged = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: merged {merged} overnight goal pairs into 23-6')


if __name__ == '__main__':
    main()
