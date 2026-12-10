"""KenshiShop 1.1.2 data recipe: traders restock once per 7 game days.

The author's decision (2026-12-08): every KenshiShop trader refreshes stock and
money once per week. 'vendors refresh time' is the squad template field (game
hours) that Kenshi uses for vendor restock (FCS: squad -> vendors refresh time;
vanilla shops mostly 24). Base mod had 24 (Armour 12); KenshiShop_MoreItemsCompat
copied 8/16 from 'shops have more items +'. Both now use 168. Item amounts and
money are unchanged.

Run from the repository root:  python Development/build_1_1_2.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

HOURS = 168.0
TRADERS = {f'{n}-KenshiShop.mod'.encode() for n in (300, 303, 305, 307, 309)}
FIELD = b'vendors refresh time'
FILES = [ROOT / 'KenshiShop/KenshiShop.mod',
         ROOT / 'KenshiShop_MoreItemsCompat/KenshiShop_MoreItemsCompat.mod']


def apply(mod, add_missing=True):
    changed = []
    for rec in mod['records']:
        if rec.get('typecode') != 52 or rec['strid'] not in TRADERS:
            continue
        fields = rec['float']
        for i, (k, v) in enumerate(fields):
            if k == FIELD:
                if v != HOURS:
                    fields[i] = (k, HOURS)
                    changed.append(rec['name'].decode('utf-8', 'replace'))
                break
        else:
            # A compatibility override without this field inherits the base value.
            if add_missing:
                fields.append((FIELD, HOURS))
                changed.append(rec['name'].decode('utf-8', 'replace'))
    return changed


def main():
    for path in FILES:
        if not path.exists():  # KenshiShop_MoreItemsCompat removed in 1.1.4-test3
            continue
        data = path.read_bytes()
        mod = km.desserializar(data)
        assert km.serializar(mod) == data, f'{path.name}: round-trip not exact'
        changed = apply(mod, add_missing=path.name == 'KenshiShop.mod')
        out = km.serializar(mod)
        assert not apply(km.desserializar(out), add_missing=path.name == 'KenshiShop.mod'), 'not idempotent'
        if out != data:
            path.write_bytes(out)
        print(f'{path.name}: vendors refresh time -> {HOURS:g} h for {changed}')


if __name__ == '__main__':
    main()
