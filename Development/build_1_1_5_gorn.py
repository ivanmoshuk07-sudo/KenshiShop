"""KenshiShop 1.1.5-test2 data recipe: the security chief looks like the author's hero "Горн".

Source: save "Gorn" (2026-12-12), player platoon file
Development/references_1_1_5/gorn_player_platoon.platoon, record type 66
CHARACTER_APPEARANCE (itemType enum, KenshiLua EnumsReference). The hero is a
vanilla Scorchlander (18019-gamedata.base); our chief uses the KS NoSever copy
7102 'KS NoSever: Scorchlander'.

  - 11920 'KS Gorn appearance' (type 66): exact copy of the hero's appearance
    values (face sliders, body, skin tone, hair, beard, head, idle stance, age,
    gender); its 'race' reference is 7102 instead of 18019.
  - 310 'KS Police: Начальник охраны (1)': race override = 7102 only.
Core/Police/NPC/GornLook.lua copies 11920 onto a newly created chief at spawn
(and onto a chief hired as replacement) and names him "Горн". Hair/beard/head
references that are missing in the current game are skipped at runtime.

Run from the repository root:  python Development/build_1_1_5_gorn.py
Idempotent.
"""
import copy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
SOURCE = ROOT / 'Development/references_1_1_5/gorn_player_platoon.platoon'
LOOK = b'11920-KenshiShop.mod'
CHIEF_SQUAD = b'310-KenshiShop.mod'
VANILLA_RACE = b'18019-gamedata.base'
KS_RACE = b'7102-KenshiShop.mod'


def look_record():
    save = km.desserializar(SOURCE.read_bytes())
    src = [r for r in save['records'] if r['typecode'] == 66]
    assert len(src) == 1, len(src)
    rec = copy.deepcopy(src[0])
    assert rec['extra'] == [(b'race', [(VANILLA_RACE, 0, 0, 0)])], rec['extra']
    rec.update({'instance_count': 0, 'id': 0, 'name': km.b('KS Gorn appearance'), 'strid': LOOK,
                'mod_data_type': 16, 'extra': [(b'race', [(KS_RACE, 0, 0, 0)])], 'instances': []})
    return rec


def apply(mod):
    changed = 0
    by = {r['strid']: r for r in mod['records']}
    if LOOK not in by:
        mod['records'].append(look_record())
        changed += 1
    squad = by[CHIEF_SQUAD]
    for i, (cat, rows) in enumerate(squad['extra']):
        if cat == b'race override' and [r[0] for r in rows] != [KS_RACE]:
            keep = [r for r in rows if r[0] == KS_RACE]
            assert len(keep) == 1, [r[0] for r in rows]
            squad['extra'][i] = (cat, keep)
            changed += 1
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
    print(f'{MOD.name}: Gorn appearance for the chief, {n} records changed')


if __name__ == '__main__':
    main()
