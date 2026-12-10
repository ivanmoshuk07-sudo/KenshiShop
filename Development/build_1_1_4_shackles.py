"""KenshiShop 1.1.4-test2 data recipe: no shackles in bars (Legendary of Kenshi).

Legendary of Kenshi (and its rus translation) adds the clothing item
'5131718-A_BossPlus.mod' ('Тело-Сдерживающие оковы', weight 50) to the vanilla
bar vendor list 1973-gamedata.base. Our bar references that list, so it sold
them. The author's decision (2026-12-10, option 1): remove the reference from
list 1973 in KenshiShop_LegendaryCompat (loaded after Legendary of Kenshi).
This affects every bar that uses list 1973, not only ours.

FCS marks a removed reference as (id, 2147483647, 2147483647, 2147483647);
the same form is used by GenMod, UWE and other mods in this load order.

Run from the repository root:  python Development/build_1_1_4_shackles.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop_LegendaryCompat/KenshiShop_LegendaryCompat.mod'
LIST = b'1973-gamedata.base'
ITEM = b'5131718-A_BossPlus.mod'
REMOVED = 2147483647
ROW = (ITEM, REMOVED, REMOVED, REMOVED)


def record():
    return {'instance_count': 0, 'typecode': 49, 'id': 0, 'name': b'Bar', 'strid': LIST,
            'mod_data_type': -2147483647,  # 0x80000001: changed record, as in KenshiShop_MoreItemsCompat
            'bool': [], 'float': [], 'long': [], 'vec3': [], 'vec4': [], 'string': [], 'filename': [],
            'extra': [(b'clothing', [ROW])], 'instances': []}


def apply(mod):
    for rec in mod['records']:
        if rec['strid'] == LIST:
            for cat, items in rec['extra']:
                if cat == b'clothing' and ROW in items:
                    return 0
            raise AssertionError('list 1973 already present in a different form')
    mod['records'].append(record())
    return 1


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: shackles removed from bar list 1973 ({n} record added)')


if __name__ == '__main__':
    main()
