"""Add Bim using the merged vanilla Bonedog and the existing chief service format."""
import argparse
from pathlib import Path

import kenshimod as km
from build_beta8_3 import merged, sid

RACE, DOG, SQUAD, DUTY, FOLLOW, ASK, OFFER, YES, NO = range(11700, 11709)


def build(source, vanilla_dir):
    mod = km.ler(source)
    by_id = {row['strid']: row for row in mod['records']}
    vanilla = {row['strid']: row for row in km.ler(vanilla_dir / 'gamedata.base')['records']}
    rebirth = {row['strid']: row for row in km.ler(vanilla_dir / 'rebirth.mod')['records']}

    def add(original, number, name):
        assert sid(number) not in by_id
        row = km.clonar_registro(original, sid(number), name)
        row.update(id=number, mod_data_type=16, instance_count=0, instances=[])
        mod['records'].append(row)
        return row

    def ref(number, *values):
        return (sid(number) if isinstance(number, int) else number, *values)

    race_id = b'3976-gamedata.base'
    race = add(merged(vanilla[race_id], rebirth[race_id]), RACE, 'KS Bonedog')
    assert race['typecode'] == 7 and dict(race['extra'])[b'AI Goals']
    dog_id = b'3979-gamedata.base'
    original = merged(vanilla[dog_id], rebirth[dog_id])
    dog = add(original, DOG, 'Бим')
    assert dog['typecode'] == 76 and dict(dog['extra'])[b'death items']
    # Animations are additive lists in the two base files.
    animations = dict(vanilla[dog_id]['extra'])[b'animations'] + dict(rebirth[dog_id]['extra'])[b'animations']
    dog['extra'] = [(key, value) for key, value in dog['extra']
                    if key not in {b'death items', b'race', b'animations'}]
    dog['extra'] += [(b'race', [ref(RACE, 100, 0, 0)]), (b'animations', list(dict.fromkeys(animations)))]
    squad = add(by_id[sid(11000)], SQUAD, 'KS Chief services: Bim')
    squad['extra'] = [
        (b'faction', [ref(400, 0, 0, 0)]),
        (b'animals', [ref(DOG, 1, 1, 0)]),  # same puppy age as the vanilla dog start
    ]

    base_follow = vanilla[b'5092-gamedata.base']
    assert dict(base_follow['long'])[b'targeting'] == 3
    follow = add(base_follow, FOLLOW, 'KS Bim follows chief')
    assert km.set_campo(follow, 'long', 'classification', 1)
    duty = add(by_id[sid(11001)], DUTY, 'KS Bim town watch')
    duty['extra'] = [(b'Leader AI Goals', [
        ref(b'2825-gamedata.base', 0, 24, 0),
        ref(b'1535072-rebirth.mod', 0, 24, 0),
        ref(FOLLOW, 6, 23, 0),
        ref(10014, 0, 6, 0),
        ref(10014, 23, 24, 0),
    ])]

    for number, donor, name, line, children in [
        (ASK, 11105, 'KS Chief: ask about a dog', 'Что-то тебе одиноко.', (OFFER,)),
        (OFFER, 11400, 'KS Chief: offer Bim', 'Да, скучно стоять одному. Может, купим щенка? Его зовут Бим. Стоит 100 кат.', (YES, NO)),
        (YES, 11401, 'KS Chief: hire Bim', 'Давай! (100 кат)', ()),
        (NO, 11402, 'KS Chief: decline Bim', 'Фу, нет.', ()),
    ]:
        row = add(by_id[sid(donor)], number, name)
        assert km.set_campo(row, 'string', 'text0', line)
        row['extra'] = [(b'lines', [ref(child, 0, 0, 0) for child in children])] if children else []
    dict(by_id[sid(11102)]['extra'])[b'lines'].insert(-1, ref(ASK, 0, 0, 0))
    mod['unknown'] = 11800
    return mod


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('vanilla_dir', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    km.gravar(args.destination, build(args.source, args.vanilla_dir))
