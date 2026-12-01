"""Prioritize Bim's native duties over unrestricted corpse scavenging."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_8 import DUTY, FOLLOW, RACE, sid

SCAVENGE = 11813
PATROL = 11814
DUTY_NAME = b'KS Bim chief and town'
SCAVENGE_VANILLA = b'43867-gamedata.base'


def update(mod):
    records = {record['strid']: record for record in mod['records']}

    def add_task(original, number, name):
        assert original['typecode'] == 22 and sid(number) not in records
        row = km.clonar_registro(original, sid(number), name)
        row.update(id=number, mod_data_type=16, instance_count=0, instances=[])
        mod['records'].append(row)
        return row

    follow = records[sid(FOLLOW)]
    assert dict(follow['long']) == {b'classification': 1, b'ending': 0, b'enum': 44, b'targeting': 3}
    assert km.set_campo(follow, 'long', 'classification', 2)

    patrol = add_task(records[sid(10014)], PATROL, 'KS Bim patrol town')
    assert dict(patrol['long'])[b'enum'] == 36
    assert km.set_campo(patrol, 'long', 'classification', 2)

    scavenging = add_task(follow, SCAVENGE, 'KS Bim idle scavenging')
    # Vanilla eating corpses uses enum 230 with no explicit target.
    scavenging['long'] = [(b'classification', 1), (b'ending', 0), (b'enum', 230), (b'targeting', 0)]

    race_goals = dict(records[sid(RACE)]['extra'])[b'AI Goals']
    assert sum(ref == SCAVENGE_VANILLA for ref, *_ in race_goals) == 1
    race_goals[:] = [(sid(SCAVENGE) if ref == SCAVENGE_VANILLA else ref, *attrs)
                     for ref, *attrs in race_goals]

    duty = records[sid(DUTY)]
    assert duty['name'] == b'KS Bim town watch'
    duty['name'] = DUTY_NAME
    goals = dict(duty['extra'])[b'Leader AI Goals']
    assert [(start, end) for ref, start, end, _ in goals if ref == sid(10014)] == [(0, 6), (23, 24)]
    goals[:] = [(sid(PATROL) if ref == sid(10014) else ref, *attrs) for ref, *attrs in goals]
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
