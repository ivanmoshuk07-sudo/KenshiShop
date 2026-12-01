"""Remove unbound FCS corpse goals now that Joe receives a permanent furnace job."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import DESCRIPTION as PREVIOUS, DISPOSE_CORPSE, DUTY, SEARCH_CORPSE, sid


DESCRIPTION = b'KenshiShop 1.0 beta.8.4: assign the native permanent job to the staffed crematorium.'
DUTY_NAME = b'KS Undertaker service'
REPLACED_GOALS = {DISPOSE_CORPSE[0], SEARCH_CORPSE[0], sid(10013)}


def update(mod):
    assert mod['description'] == PREVIOUS
    duty = next(record for record in mod['records'] if record['strid'] == sid(DUTY))
    assert duty['name'] == b'KS Undertaker duty'
    duty['name'] = DUTY_NAME
    for _, goals in duty['extra']:
        assert REPLACED_GOALS <= {goal[0] for goal in goals}
        goals[:] = [goal for goal in goals if goal[0] not in REPLACED_GOALS]
    mod['description'] = DESCRIPTION
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
    assert km.serializar(km.ler(args.destination)) == args.destination.read_bytes()
