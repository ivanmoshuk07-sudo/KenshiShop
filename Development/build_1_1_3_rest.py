"""KenshiShop 1.1.3 data recipe: off-shift patrols rest in their own tower.

Package 12106 used vanilla 'obey the AI package (non urgent)' (task 214,
RELAX_IN_TOWN_PACKAGE). When the KenshiShop bar had no free place, the game
sent the squad to a bar in its home town, another town (quicksave 2026-12-09:
KS Town Merchants_26 inside 49-713623040-2202, a Tech Hunters bar), and the
night shift then started there. Vanilla 'Stay home' (1136, task 43,
STAY_IN_HOME) keeps the squad in its home building, the police tower; vanilla
uses it in 'at home, bar' and 'stay in home relaxing'.

Run from the repository root:  python Development/build_1_1_3_rest.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
PACKAGE = b'12106-KenshiShop.mod'
RELAX = b'14543-gamedata.base'      # task 214, relax in town
STAY_HOME = b'1136-gamedata.base'   # task 43, stay in home building


def apply(mod):
    replaced = 0
    for rec in mod['records']:
        if rec['strid'] != PACKAGE:
            continue
        extra = []
        for category, refs in rec['extra']:
            new = []
            for ref in refs:
                if ref[0] == RELAX:
                    ref = (STAY_HOME,) + tuple(ref[1:])
                    replaced += 1
                new.append(ref)
            extra.append((category, new))
        rec['extra'] = extra
        return replaced
    raise AssertionError('package 12106 missing')


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: 12106 relax-in-town -> stay home ({n} references)')


if __name__ == '__main__':
    main()
