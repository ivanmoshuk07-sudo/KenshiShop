"""Remove Find and Rescue from KenshiShop's current and legacy AI packages."""
import argparse
from pathlib import Path

import kenshimod as km


RESCUE_TASKS = {105, 142, 148}
VANILLA_RESCUE = {b'51395-rebirth.mod'}  # Find and Rescue if there are beds (148)


def update(mod):
    rescue_ids = VANILLA_RESCUE | {
        row['strid'] for row in mod['records']
        if row['typecode'] == 22 and dict(row['long']).get(b'enum') in RESCUE_TASKS
    }
    for row in mod['records']:
        for category, goals in row['extra']:
            if b'AI Goals' in category:
                goals[:] = [goal for goal in goals if goal[0] not in rescue_ids]
    mod['description'] = (
        b'KenshiShop 1.0 beta.8.17: disable automatic rescue search; '
        b'synchronize faction relations on save load.'
    )
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    assert any(row['strid'] == b'12001-KenshiShop.mod' for row in mod['records'])
    km.gravar(args.destination, update(mod))
