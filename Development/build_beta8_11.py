"""Remove the native Run Away goal from Mars's delivery and duty packages."""
import argparse
from pathlib import Path

from build_beta8_9 import DUTY, TRANSIT, sid
import kenshimod as km

FLEE = (b'2543-gamedata.base', 0, 24, 0)
DUTY_NAME = b'KS Mars passive bar and town'


def update(mod):
    records = {record['strid']: record for record in mod['records']}

    transit = records[sid(TRANSIT)]
    assert transit['extra'] == [(b'Leader AI Goals', [FLEE])]
    transit['extra'] = []

    duty = records[sid(DUTY)]
    assert duty['name'] == b'KS Mars bar and town'
    goals = dict(duty['extra'])[b'Leader AI Goals']
    assert goals.count(FLEE) == 1
    goals.remove(FLEE)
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
