"""KenshiShop 1.1.5-test1 data recipe: shop trader races.

The author's decision (2026-12-10):
  - Traders of the three shops with a day shift (06-23) - engineering 303,
    armour 305, weapons 307 - get no skeleton races: 7110-7117 are removed from
    their 'race override'; Greenlander, Scorchlander, Shek and the three hive
    races (7101-7106) stay. Their guard squads are unchanged.
  - The prosthetics seller (309 squad, 7309 character) becomes the headless
    skeleton 7116 'KS NoSever: Skeleton No-Head MkII' instead of 7110
    (Core/NPC/Appearance.lua roboticsRace changes in the same build).
Existing NPCs in old saves keep their race.

Run from the repository root:  python Development/build_1_1_5_races.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
SHIFT_TRADERS = {b'303-KenshiShop.mod', b'305-KenshiShop.mod', b'307-KenshiShop.mod'}
SKELETONS = {f'{n}-KenshiShop.mod'.encode() for n in range(7110, 7118)}
OLD, NEW = b'7110-KenshiShop.mod', b'7116-KenshiShop.mod'
ROBOTICS = {b'309-KenshiShop.mod': b'race override', b'7309-KenshiShop.mod': b'race'}


def apply(mod):
    changed = 0
    seen = set()
    for rec in mod['records']:
        sid = rec['strid']
        if sid in SHIFT_TRADERS:
            seen.add(sid)
            for i, (cat, rows) in enumerate(rec['extra']):
                if cat == b'race override':
                    new = [r for r in rows if r[0] not in SKELETONS]
                    if new != rows:
                        assert len(new) == 6, [r[0] for r in new]
                        rec['extra'][i] = (cat, new)
                        changed += 1
        if sid in ROBOTICS:
            seen.add(sid)
            for i, (cat, rows) in enumerate(rec['extra']):
                if cat == ROBOTICS[sid]:
                    names = [r[0] for r in rows]
                    if names == [OLD]:
                        rec['extra'][i] = (cat, [(NEW,) + tuple(rows[0][1:])])
                        changed += 1
                    else:
                        assert names == [NEW], names
    assert seen == SHIFT_TRADERS | set(ROBOTICS), seen
    return changed


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: shop trader races, {n} lists changed')


if __name__ == '__main__':
    main()
