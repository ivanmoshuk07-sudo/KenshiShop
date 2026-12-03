"""Build both patrol schedules and their personal, injury-gated bed goal."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import sid


DAY, NIGHT, SIT, WAKE, BED, BED_HELPER = range(12100, 12106)


def update(mod):
    records = {row['strid']: row for row in mod['records']}

    def clone(source, number, label):
        assert sid(number) not in records
        row = km.clonar_registro(records[sid(source)], sid(number), label)
        row.update(id=number, mod_data_type=16)
        mod['records'].append(row)
        return row

    # The native planner scores waking only in bed and once fully healed.
    # Sitting is ordinary work, below a personal bed and emergency care.
    for number, label, task, priority in (
        (SIT, 'KS Patrol sit around', 275, 1),
        (WAKE, 'KS Patrol get out of bed once healed', 257, 2),
        (BED, 'KS Patrol use selected bed', 258, 2),
    ):
        row = clone(10014, number, label)
        assert km.set_campo(row, 'long', 'enum', task)
        assert km.set_campo(row, 'long', 'classification', priority)

    helper = clone(10007, BED_HELPER, 'KS Patrol personal bed')
    # Lua attaches this one goal to an individual with an available bed.
    helper['extra'] = [(b'Leader AI Goals', [(sid(BED), 0, 24, 0)])]
    for source, number, label, rest in (
        (10004, DAY, 'KS Day patrol and recovery', [(23, 24), (0, 6)]),
        (11001, NIGHT, 'KS Night patrol and recovery', [(6, 23)]),
    ):
        package = clone(source, number, label)
        for group, goals in package['extra']:
            if b'AI Goals' in group:
                goals.append((sid(WAKE), 0, 24, 0))
                goals.extend((sid(SIT), start, end, 100) for start, end in rest)

    mod['description'] = b'KenshiShop 1.0 beta.8.18: off-duty patrol rest and recovery.'
    mod['unknown'] = max(mod['unknown'], BED_HELPER + 1)
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
