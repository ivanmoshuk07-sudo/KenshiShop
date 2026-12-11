"""KenshiShop 1.1.4-test4 data recipe: new building "KS: Путевая станция".

The author's request (2026-12-10): a bar with medical goods and clothing in
the vanilla L-House (Г-дом), furnished like the vanilla Waystation bar, with a
trader and two guards, built and run exactly like our other L-House shops.
All records are new clones; no existing record is changed, so old saves are
unaffected.

  107  building   <- 102 KS: Магазин доспехов (same L-House geometry, cost, time)
  207  research   <- 200 KS: Бар (level 3, 6 h, 2x Инженерные исследования)
  313  trader squad <- 305 KS Armour: Trader (1)
  7804 guard squad  <- 7802 KS Armour: Separate Guards (2)
  7311 trader character <- 7305 Продавец доспехов
  7312 guard character  <- 7306 Охранник магазина доспехов

Trader catalogue: vanilla Waystation bar lists with their vanilla weights
(1973 Bar 100, 44862 medical and travel supplies 35, 95785 crossbow ammo - high
20) plus 1007 clothing vendor 100 and 1008 hats vendor ronin 100 (weights of the
vanilla 'Shop clothes' and 'shop hats ronin'). Amount 1500 (author), money
500000, refresh 168 h. Quality as our armour shop 305: crossbow/robotics
levels 3, gear artifacts base value 150000, item artifacts 0.

Run from the repository root:  python Development/build_1_1_4_waystation.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'


def sid(n):
    return f'{n}-KenshiShop.mod'.encode()


VENDORS = [(b'1973-gamedata.base', 100), (b'44862-rebirth.mod', 35), (b'95785-rebirth.mod', 20),
           (b'1007-gamedata.base', 100), (b'1008-gamedata.base', 100)]
TRADER_LONG = {'vendors fill total amount': 1500, 'vendor money': 500000, 'crossbow levels': 3,
               'robotics levels': 3, 'gear artifacts base value': 150000, 'item artifacts base value': 0}

# new id: (source id, name)
CLONES = {
    107: (102, 'KS: Путевая станция'),
    207: (200, 'KS: Путевая станция'),
    313: (305, 'KS Waystation: Trader (1)'),
    7804: (7802, 'KS Waystation: Separate Guards (2)'),
    7311: (7305, 'Бармен станции'),
    7312: (7306, 'Охранник путевой станции'),
}


def _set(fields, name, value):
    name = km.b(name)
    for i, (k, _) in enumerate(fields):
        if k == name:
            fields[i] = (k, value)
            return
    fields.append((name, value))


def _set_list(rec, cat, rows):
    cat = km.b(cat)
    rec['extra'] = [(c, items) for c, items in rec['extra'] if c != cat] + [(cat, rows)]


def _replace_refs(rec, cat, old, new):
    cat = km.b(cat)
    rec['extra'] = [(c, [((new if n == old else n), v0, v1, v2) for n, v0, v1, v2 in items]) if c == cat
                    else (c, items) for c, items in rec['extra']]


def build(by):
    out = {}
    for new, (src, name) in CLONES.items():
        out[new] = km.clonar_registro(by[sid(src)], sid(new), name)
    b = out[107]
    _set(b['string'], 'Description', km.b('KenshiShop 1.1.4: L-House with the vanilla Waystation bar interior; bar, medical goods and clothing.'))
    r = out[207]
    _replace_refs(r, 'enable buildings', sid(100), sid(107))
    assert [n for c, items in r['extra'] if c == b'enable buildings' for n, *_ in items] == [sid(107)]
    t = out[313]
    _replace_refs(t, 'leader', sid(7305), sid(7311))
    _set_list(t, 'vendors', [(s, w, 0, 0) for s, w in VENDORS])
    for k, v in TRADER_LONG.items():
        _set(t['long'], k, v)
    _set(t['float'], 'vendors refresh time', 168.0)
    g = out[7804]
    _replace_refs(g, 'leader', sid(7306), sid(7312))
    _replace_refs(g, 'squad', sid(7306), sid(7312))
    return out


def apply(mod):
    by = {r['strid']: r for r in mod['records']}
    present = [n for n in CLONES if sid(n) in by]
    if present:
        assert len(present) == len(CLONES), f'partial waystation records: {present}'
        return 0
    new = build(by)
    for n in CLONES:
        mod['records'].append(new[n])
    return len(new)


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: waystation records added: {n}')


if __name__ == '__main__':
    main()
