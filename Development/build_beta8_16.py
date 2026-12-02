"""Give Mars and the undertaker the native town patrol as their idle duty."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import sid

MARS = 12000
JOE = 12001
MARS_LABEL = b'KS Mars town patrol'
JOE_LABEL = b'KS Undertaker service and patrol'
PATROL = (sid(10014), 0, 24, 30)


def update(mod):
    records = {row['strid']: row for row in mod['records']}

    def add(number, name, source, goals):
        assert sid(number) not in records
        package = km.clonar_registro(source, sid(number), name)
        package.update(id=number, mod_data_type=16, extra=[(b'Leader AI Goals', goals)])
        mod['records'].append(package)

    add(MARS, MARS_LABEL, records[sid(11904)], [PATROL])
    joe = records[sid(11602)]
    add(JOE, JOE_LABEL, joe, [*dict(joe['extra'])[b'Leader AI Goals'], PATROL])

    # Keep IDs and labels used by saves while retiring the old cat schedules.
    # Lua installs the new package so existing active goal lists are refreshed.
    for number in (11803, 11904):
        records[sid(number)]['extra'] = [(b'Leader AI Goals', [PATROL])]
    mod['description'] = b'KenshiShop 1.0 beta.8.16: all-day town patrol for Mars and idle undertaker.'
    mod['unknown'] = max(mod['unknown'], 12100)
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
