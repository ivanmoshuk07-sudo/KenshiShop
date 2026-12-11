"""KenshiShop 1.1.4-test7 data recipe: Waystation armour and headwear pool.

The author's request (2026-12-10): the Waystation sells all light and medium
armour pieces and all non-heavy headwear, vanilla and from mods, but no plain
clothing; technical items (devices, placeholders, WIP, attachments, shackles)
excluded; amount stays 1500.

  - New vendor list 11910 'KS Waystation: armour pool' (type 49, category
    'clothing', entries (item, 0, 100, 0) and 'items count' as in the vanilla
    clothing/hat lists). The file holds only the VANILLA items that match, so the
    shop works even without Lua; items from mods are appended in memory at load
    by Core/NPC/ArmourPool.lua (no dependency on any mod).
  - 313 'KS Waystation: Trader (1)': lists 1007 clothing vendor and 1008 hats
    vendor ronin are replaced by 11910 with their combined weight 200.

Rule (same as ArmourPool.lua): ARMOUR records (type 3) with 'class' 1 (light)
or 2 (medium) in any slot except devices (10, 11); plus 'class' 0 only in head
slots 3 and 4; never 'class' 3 (heavy); names starting with '!' or containing
placeholder/wip/attachment/haircut/shackle/кандал/оков/dont use are skipped.

Run from the repository root:  python Development/build_1_1_4_waystation_pool.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
POOL = b'11910-KenshiShop.mod'
TRADER = b'313-KenshiShop.mod'
ITEMS_COUNT = 120
BAD = ('placeholder', 'wip', 'attachment', 'haircut', 'кандал', 'shackle', 'оков', 'dont use', 'do not use')



def vanilla_items():
    path = ROOT / 'Development/references_1_1_4/waystation_pool_vanilla.txt'
    return [line.split('\t')[0].encode() for line in path.read_text(encoding='utf-8').splitlines()
            if line and not line.startswith('#')]


def eligible(cls, slot, name):
    if cls is None or slot is None or slot in (10, 11) or cls == 3:
        return False
    if cls == 0 and slot not in (3, 4):
        return False
    low = name.lower()
    return not (name.startswith('!') or any(w in low for w in BAD))


def pool_record(items):
    return {'instance_count': 0, 'typecode': 49, 'id': 0, 'name': km.b('KS Waystation: armour pool'),
            'strid': POOL, 'mod_data_type': 16,
            'bool': [], 'float': [(b'money item prob', 0.0)],
            'long': [(b'items count', ITEMS_COUNT), (b'money item max', 0), (b'money item min', 0)],
            'vec3': [], 'vec4': [], 'string': [], 'filename': [],
            'extra': [(b'clothing', [(s, 0, 100, 0) for s in items])], 'instances': []}


def apply(mod):
    by = {r['strid']: r for r in mod['records']}
    changed = 0
    if POOL not in by:
        mod['records'].append(pool_record(vanilla_items()))
        changed += 1
    t = by[TRADER]
    for i, (cat, rows) in enumerate(t['extra']):
        if cat == b'vendors':
            names = [r[0] for r in rows]
            if POOL in names:
                return changed
            new = [r for r in rows if r[0] not in (b'1007-gamedata.base', b'1008-gamedata.base')]
            assert len(new) == len(rows) - 2, names
            new.append((POOL, 200, 0, 0))
            t['extra'][i] = (cat, new)
            return changed + 1
    raise AssertionError('313 has no vendors')


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: waystation armour pool, {n} records changed')


if __name__ == '__main__':
    main()
