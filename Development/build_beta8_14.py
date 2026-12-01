"""Add native day/night schedules for the three KenshiShop patrols."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import sid

DAY = (6, 23)
NIGHT = (23, 6)  # Single overnight range, as in the vanilla Shop package.
PATROL = sid(10014)
FOLLOW = sid(10015)
TAVERN_REST = b'14500-gamedata.base'  # RELAX_IN_TOWN_PACKAGE, priority 1.
TOWER_REST = 11903
PACKAGES = (
    (11900, 'KS Day patrol and tavern rest', DAY, TAVERN_REST, NIGHT),
    (11901, 'KS Night patrol and tavern rest', NIGHT, TAVERN_REST, DAY),
    (11902, 'KS Day patrol and tower rest', DAY, sid(TOWER_REST), NIGHT),
)


def update(mod):
    records = {row['strid']: row for row in mod['records']}
    source = records[sid(10004)]

    def clone(original, number, name):
        assert sid(number) not in records
        row = km.clonar_registro(original, sid(number), name)
        row.update(id=number, mod_data_type=16)
        mod['records'].append(row)
        return row

    # Stay home / use indoor furniture, with the same priority as tavern rest.
    home = clone(records[PATROL], TOWER_REST, 'KS Stay home indoors')
    assert km.set_campo(home, 'long', 'enum', 43)

    for number, name, patrol_hours, rest, rest_hours in PACKAGES:
        package = clone(source, number, name)
        if rest == TAVERN_REST:
            # Vanilla "town thugs night patrol + day bar" uses this signal
            # to select a bar and suitable furniture in the current town.
            assert km.set_campo(package, 'long', 'signal func', 17)
        for category, goals in package['extra']:
            leader = category == b'Leader AI Goals'
            duty = PATROL if leader else FOLLOW
            assert sum(goal[0] == duty for goal in goals) == 1
            goals[:] = [goal for goal in goals if goal[0] != duty]
            goals.append((duty, *patrol_hours, 30 if leader else 100))
            goals.append((rest, *rest_hours, 100))

    mod['unknown'] = max(mod['unknown'], 12000)
    mod['description'] = b'KenshiShop 1.0 beta.8.14: native tavern and tower rest for all three patrols.'
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = km.ler(args.source)
    assert km.serializar(mod) == args.source.read_bytes()
    km.gravar(args.destination, update(mod))
