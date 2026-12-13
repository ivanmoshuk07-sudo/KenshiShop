"""KenshiShop 1.1.5-test8 data recipe: patrols stay in the player's town.

Facts (Steam guide "MODガイド AI編", id 3388354938; mod 'more building' package
"*G patrol player town" = signal 15 + unloaded 1):
  * a package's destination town comes from its signal function; signal 0 and
    other unlisted signals use the HOMETOWN. Our NPC hometown is a native NPC town
    (OriginTown.lua), so patrols walked to the vanilla Waystation;
  * signal 15 (SIG_DEFEND_PLAYER_TOWN_TIMED) targets the nearest player base;
  * unloaded func 1 (UPJOB_PATROL_TOWN) has no effect; 4 = go to hometown,
    5 = travel to package target (empty for our patrols).

Changes:
  * 12100 'KS Day patrol and recovery', 12101 'KS Night patrol and recovery':
    signal 0 -> 15, unloaded 5 -> 1.
  * 12106 'KS Patrol hang out in a bar' (kept for old saves): unloaded 4 -> 1.
  * 12107 'KS Patrol rest in tower' (new, replaces the bar for patrol rest):
    signal 15, unloaded 1; same care/defence goals as 12106 without the bar
    (214), 'Patrol hometown (fluff)', 'Shopping' and 'Follow leader'; plus
    'Stay home, sit around, use stuff INDOORS' (43).
    test10: 'KSB2 Go home and rest' (239) removed (a robot/skeleton patrolman went
    looking for a skeleton bed outside the town); squad members follow the leader
    again ('Follow leader' 1166, as in 12106). Tired patrolmen get a free tower bed
    of the right kind (normal or skeleton repair) from Core/NPC/PatrolRest.lua.

Run from the repository root: python Development/build_1_1_5_patrol_ai.py  (idempotent)
"""
import copy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
DAY, NIGHT, BAR = b'12100-KenshiShop.mod', b'12101-KenshiShop.mod', b'12106-KenshiShop.mod'
REST = b'12107-KenshiShop.mod'
DROP = {b'14543-gamedata.base', b'57336-__dont commit.mod', b'969-gamedata.base', b'10016-KenshiShop.mod'}
ADD = [(b'1136-gamedata.base', 0, 24, 0)]


def set_long(rec, name, value):
    rows = rec['long']
    for i, (k, v) in enumerate(rows):
        if k == name:
            if v == value:
                return 0
            rows[i] = (k, value)
            return 1
    rows.append((name, value))
    return 1


def rest_record(bar):
    rec = copy.deepcopy(bar)
    rec.update({'id': 12107, 'name': km.b('KS Patrol rest in tower'), 'strid': REST, 'instances': []})
    rec['long'] = [(b'signal func', 15), (b'unloaded func', 1), (b'clears existing jobs', 0)]
    extra = []
    for cat, rows in rec['extra']:
        if cat == b'Slave AI Goals':
            extra.append((cat, rows))
            continue
        kept = [r for r in rows if r[0] not in DROP]
        extra.append((cat, kept + [r for r in ADD if r[0] not in {k[0] for k in kept}]))
    rec['extra'] = extra
    return rec


def apply(mod):
    by = {r['strid']: r for r in mod['records']}
    n = 0
    for sid in (DAY, NIGHT):
        n += set_long(by[sid], b'signal func', 15)
        n += set_long(by[sid], b'unloaded func', 1)
    n += set_long(by[BAR], b'unloaded func', 1)
    if REST not in by:
        mod['records'].append(rest_record(by[BAR]))
        n += 1
    else:
        wanted = rest_record(by[BAR])
        rec = by[REST]
        for field in ('long', 'extra'):
            if rec[field] != wanted[field]:
                rec[field] = wanted[field]
                n += 1
    return n


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: patrol AI stays in the player town, {n} values changed')


if __name__ == '__main__':
    main()
