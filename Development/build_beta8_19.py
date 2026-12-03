"""Remove carry-to-bed goals from current and legacy packages, keeping save IDs."""
from pathlib import Path
import argparse

import kenshimod as km


def update(mod):
    carry_ids = {b'2791-gamedata.base'} | {
        row['strid'] for row in mod['records']
        if row['typecode'] == 22 and dict(row['long']).get(b'enum') == 106
    }
    for row in mod['records']:
        for group, goals in row['extra']:
            if b'AI Goals' in group:
                goals[:] = [goal for goal in goals if goal[0] not in carry_ids]
    mod['description'] = b'KenshiShop 1.0 beta.8.19: remove NPC rescue carry goals.'
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    km.gravar(args.destination, update(km.ler(args.source)))
