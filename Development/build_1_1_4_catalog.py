"""KenshiShop 1.1.4-test1 data recipe: fixed trader catalogue in our own records.

Until 1.1.3 Core/NPC/Catalog.lua copied, at runtime, the 'vendors' lists and
every vendor/quality number of a vanilla donor squad (World's End Bar 58699,
Armour King 50249, Scraphouse 56154, Adventurer Mechanical Shop 44855) into our
trader templates. The author's decision (2026-12-10): our templates carry their
own fixed catalogue; the runtime copy is removed (Catalog.lua, same build).

  - 'vendors': the vanilla lists the donors gave in the KenshiShop log of
    2026-12-09 (NPC_CATALOG84), without lists that other mods add to the donor
    squads (those go to separate compatibility patches). Weights as in that log.
    Mods that add items INTO these vanilla lists (UWE, GenMod, ...) still reach
    us, because the game merges those edits into the list records at load.
  - amounts: 'vendors fill total amount' bar 1000, engineering 2000, weapons
    270, armour 240 (2x the donor's 120, author's request), robotics 150;
    'vendor money' 500000; 'vendors refresh time' 168 h (1.1.2 decision).
  - quality: crossbow/robotics levels and artifacts base values from the
    VANILLA donor records (rebirth.mod), plus Scraphouse 'special map items'.

Run from the repository root:  python Development/build_1_1_4_catalog.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
MONEY = 500000
HOURS = 168.0

# strid -> settings
CATALOG = {
    b'300-KenshiShop.mod': {  # bar  <- worlds end Bar 58699-rebirth.mod
        'vendors': [(b'1973-gamedata.base', 100), (b'44862-rebirth.mod', 10),
                    (b'58059-Dialogue.mod', 2), (b'58057-Dialogue.mod', 2)],
        'fill': 1000, 'crossbow': 1, 'robotics': 1, 'gear_art': 0, 'item_art': 0,
    },
    b'303-KenshiShop.mod': {  # engineering <- Adventurer Mechanical Shop 44855 + Scraphouse tech
        'vendors': [(b'1502-gamedata.base', 1000), (b'44857-rebirth.mod', 100),
                    (b'49375-rebirth.mod', 30), (b'56149-rebirth.mod', 7)],
        'fill': 2000, 'crossbow': 1, 'robotics': 1, 'gear_art': 0, 'item_art': 20000,
    },
    b'305-KenshiShop.mod': {  # armour <- armour king 50249-rebirth.mod
        'vendors': [(b'50319-rebirth.mod', 100)],
        'fill': 240, 'crossbow': 3, 'robotics': 3, 'gear_art': 150000, 'item_art': 0,
    },
    b'307-KenshiShop.mod': {  # weapons <- Scraphouse 56154-rebirth.mod
        'vendors': [(b'52319-rebirth.mod', 100), (b'56149-rebirth.mod', 7),
                    (b'49375-rebirth.mod', 30)],
        'fill': 270, 'crossbow': 4, 'robotics': 4, 'gear_art': 300000, 'item_art': 50000,
        'special map items': [(b'1533730-rebirth.mod', 1)],
    },
    b'309-KenshiShop.mod': {  # robotics: own list unchanged, amounts only
        'fill': 150,
    },
}


def _upsert(fields, name, value):
    name = km.b(name)
    for i, (k, v) in enumerate(fields):
        if k == name:
            if v != value:
                fields[i] = (k, value)
                return True
            return False
    fields.append((name, value))
    return True


def _set_list(rec, cat, rows):
    cat = km.b(cat)
    new = [(sid, w, 0, 0) for sid, w in rows]
    for i, (c, items) in enumerate(rec['extra']):
        if c == cat:
            if items != new:
                rec['extra'][i] = (c, new)
                return True
            return False
    rec['extra'].append((cat, new))
    return True


def apply(mod):
    changed = 0
    seen = set()
    for rec in mod['records']:
        cfg = CATALOG.get(rec['strid'])
        if rec.get('typecode') != 52 or cfg is None:
            continue
        seen.add(rec['strid'])
        c = False
        c |= _upsert(rec['long'], 'vendors fill total amount', cfg['fill'])
        c |= _upsert(rec['long'], 'vendor money', MONEY)
        c |= _upsert(rec['float'], 'vendors refresh time', HOURS)
        if 'vendors' in cfg:
            c |= _set_list(rec, 'vendors', cfg['vendors'])
            c |= _upsert(rec['long'], 'crossbow levels', cfg['crossbow'])
            c |= _upsert(rec['long'], 'robotics levels', cfg['robotics'])
            c |= _upsert(rec['long'], 'gear artifacts base value', cfg['gear_art'])
            c |= _upsert(rec['long'], 'item artifacts base value', cfg['item_art'])
        if 'special map items' in cfg:
            c |= _set_list(rec, 'special map items', cfg['special map items'])
        changed += c
    assert seen == set(CATALOG), f'missing trader records: {set(CATALOG) - seen}'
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
    print(f'{MOD.name}: trader catalogue fixed, {n} records changed')


if __name__ == '__main__':
    main()
