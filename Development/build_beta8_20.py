"""Build the off-duty patrol variant of vanilla 14499-gamedata.base."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import sid
from build_beta8_18 import DAY, NIGHT, SIT, WAKE

BAR = 12106
# Vanilla 'hang out in a bar', including its native signal and unloaded behavior.
BAR_LEADER = [
    (b'2825-gamedata.base', 0, 24, 0),
    (b'57336-__dont commit.mod', 0, 24, 3),
    (b'14543-gamedata.base', 0, 24, 0),
    (b'62008-rebirth.mod', 0, 24, 0),
    (b'969-gamedata.base', 0, 24, 50),
]


def update(mod):
    records = {r['strid']: r for r in mod['records']}
    for number in (DAY, NIGHT):
        for _, jobs in records[sid(number)]['extra']:
            jobs[:] = [job for job in jobs if job[0] != sid(SIT)]

    assert sid(BAR) not in records
    bar = km.clonar_registro(records[sid(DAY)], sid(BAR), 'KS Patrol hang out in a bar')
    bar.update(id=BAR, mod_data_type=16)
    assert km.set_campo(bar, 'long', 'signal func', 17)
    assert km.set_campo(bar, 'long', 'unloaded func', 4)
    for group, jobs in bar['extra']:
        # Retain emergency care and conditional waking. Followers accompany
        # the leader, as they do in the travelling Merchant Nomads package.
        jobs[:] = [job for job in jobs if job[0] not in (sid(10014), sid(10015))]
        leisure = BAR_LEADER if group == b'Leader AI Goals' else [
            (b'1166-gamedata.base', 0, 24, 0), (b'14543-gamedata.base', 0, 24, 0)]
        for job in leisure:
            if job not in jobs:
                jobs.append(job)
        assert (sid(WAKE), 0, 24, 0) in jobs
    bar['extra'].append((b'Slave AI Goals', [(b'3394-gamedata.base', 0, 24, 0)]))
    mod['records'].append(bar)
    mod['unknown'] = max(mod['unknown'], BAR + 1)
    mod['description'] = b'KenshiShop 1.0 beta.8.20: patrol bar shifts and NPC activity journal.'
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    km.gravar(args.destination, update(km.ler(args.source)))
