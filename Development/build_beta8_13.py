"""Use the existing rotation of native bar nodes for Mars's daytime shift."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_9 import DUTY, sid
from build_beta8_11 import DUTY_NAME as OLD_NAME

DUTY_NAME = b'KS Mars bar rounds'


def update(mod):
    duty = next(record for record in mod['records'] if record['strid'] == sid(DUTY))
    assert duty['name'] == OLD_NAME
    goals = dict(duty['extra'])[b'Leader AI Goals']
    assert goals == [(b'1136-gamedata.base', 6, 23, 0),
                     (sid(10014), 0, 6, 0), (sid(10014), 23, 24, 0)]
    goals.pop(0)
    duty['name'] = DUTY_NAME
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
