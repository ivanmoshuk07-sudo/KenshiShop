"""Restore the pre-rest patrol jobs and give Mars one native overnight goal."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import sid

# Keep the saved package identifiers and labels for beta.8.14 saves. Their
# jobs now match the original packages while Lua migrates to the original ID.
PATROL_ALIASES = ((11900, 10004), (11901, 11001), (11902, 10002))
MARS_PACKAGE = 11904
MARS_LABEL = b'KS Mars bar and city patrol'


def update(mod):
    records = {row['strid']: row for row in mod['records']}

    for alias_id, original_id in PATROL_ALIASES:
        alias = records[sid(alias_id)]
        original = records[sid(original_id)]
        restored = km.clonar_registro(original, alias['strid'], alias['name'])
        alias.update(restored, id=alias_id, mod_data_type=alias['mod_data_type'])

    obsolete = records[sid(11903)]
    assert dict(obsolete['long'])[b'enum'] == 43
    mod['records'].remove(obsolete)

    old = records[sid(11803)]
    assert old['name'] == b'KS Mars bar rounds' and sid(MARS_PACKAGE) not in records
    mars = km.clonar_registro(old, sid(MARS_PACKAGE), MARS_LABEL)
    mars.update(id=MARS_PACKAGE, mod_data_type=16)
    # PATROL_TOWN at priority 1. Use the vanilla overnight syntax and the
    # same positive patrol weight as the locally observed working night squad.
    mars['extra'] = [(b'Leader AI Goals', [(sid(10014), 23, 6, 30)])]
    mod['records'].append(mars)

    mod['description'] = b'KenshiShop 1.0 beta.8.15: original patrol duties and native Mars night patrol.'
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
