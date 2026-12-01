"""Build Mars from the attributed Fripouille model and Kenshi's native goals."""
import argparse
from hashlib import sha256
from pathlib import Path

import kenshimod as km
from build_beta8_3 import merged, sid

RACE, CAT, SQUAD, DUTY, PACKAGE, ROOT, GREETING, ASK, OFFER, YES, NO, BITE, TRANSIT = range(11800, 11813)
ASSET_DIR = Path('character/animals/mars')
FILES = {
    'cat.mesh': 'ksm.mesh',
    'cat.skeleton': 'ksm.skeleton',
    'cat_col.dds': 'ksm_albedo.dds',
    'cat_norm.dds': 'ksm_normal.dds',
}


def ref(number, *values):
    return (sid(number) if isinstance(number, int) else number, *values)


def build(source, vanilla_dir, workshop):
    mod = km.ler(source)
    assert mod['unknown'] == 11800
    assert km.serializar(mod) == source.read_bytes()
    by_id = {row['strid']: row for row in mod['records']}
    donor = {row['strid']: row for row in km.ler(workshop / 'The Cat Mod.mod')['records']}

    def add(original, number, name):
        assert sid(number) not in by_id
        row = km.clonar_registro(original, sid(number), name)
        row.update(id=number, mod_data_type=16, instance_count=0, instances=[])
        mod['records'].append(row)
        return row

    race = add(donor[b'10-The Cat Mod.mod'], RACE, 'KS Mars Cat')
    race['extra'] = [(key, refs) for key, refs in race['extra'] if key == b'combat anatomy']
    assert race['typecode'] == 7 and race['extra']
    prefix = b'./mods/KenshiShop/character/animals/mars/'
    race['filename'] = [(key, prefix + FILES[path.rsplit(b'\\', 1)[-1].decode()].encode()
                         if path.startswith(b'.\\mods\\The Cat Mod\\') else path)
                        for key, path in race['filename']]
    cat = add(donor[b'13-The Cat Mod.mod'], CAT, 'Марс')
    assert cat['typecode'] == 76 and dict(cat['extra'])[b'animations']
    cat['extra'] = [(key, refs) for key, refs in cat['extra'] if key in {b'animations', b'strafe anim'}]
    # An empty weapon slot on a vanilla animal can produce a random weapon.
    # Provide a harmless data entry with no inventory pickup mesh.
    bite = add(donor[b'22-The Cat Mod.mod'], BITE, 'KS Mars harmless bite')
    assert km.set_campo(bite, 'bool', 'has collision', 0)
    for field in ('bleed mult', 'blunt damage multiplier', 'cut damage multiplier',
                  'min cut damage mult', 'pierce damage multiplier'):
        assert km.set_campo(bite, 'float', field, 0.0)
    cat['extra'] += [(b'race', [ref(RACE, 100, 0, 0)]), (b'weapon', [ref(BITE, 0, 0, 0)])]
    squad = add(by_id[sid(11702)], SQUAD, 'KS Bar services: Mars')
    squad['extra'] = [(b'faction', [ref(400, 0, 0, 0)]), (b'animals', [ref(CAT, 1, 1, 100)]),
                      (b'AI packages', [ref(TRANSIT, 0, 0, 0)])]

    flee = ref(b'2543-gamedata.base', 0, 24, 0)
    transit = add(by_id[sid(7604)], TRANSIT, 'KS Mars delivery')
    transit['extra'] = [(b'Leader AI Goals', [flee])]
    duty = add(by_id[sid(11703)], DUTY, 'KS Mars bar and town')
    duty['extra'] = [(b'Leader AI Goals', [
        flee,
        ref(b'1136-gamedata.base', 6, 23, 0),  # native stay at home (indoors)
        ref(10014, 0, 6, 0),
        ref(10014, 23, 24, 0),
    ])]

    # Preserve the base trader's conditions, thief branch and trade choices.
    # Only the KenshiShop bartender receives this scoped higher-score clone.
    stock = {}
    trader_conditions = {}
    needed = {b'161-gamedata.quack', b'181-gamedata.quack'}
    for name in ('gamedata.base', 'Newwworld.mod', 'Dialogue.mod', 'rebirth.mod'):
        for row in km.ler(vanilla_dir / name)['records']:
            key = row['strid']
            if key in needed:
                stock[key] = merged(stock[key], row) if key in stock else row
                if key == b'161-gamedata.quack':
                    for condition in dict(row['extra']).get(b'conditions', []):
                        trader_conditions[condition[0]] = condition
    package = add(by_id[sid(11100)], PACKAGE, 'KS Bar services dialogue package')
    package['extra'] = [(b'dialogs', [ref(ROOT, 1, 0, 0)])]
    root = add(stock[b'161-gamedata.quack'], ROOT, 'KS Bar trade and Mars')
    assert km.set_campo(root, 'long', 'score bonus', 1)
    dict(root['extra'])[b'conditions'][:] = trader_conditions.values()
    refs = dict(root['extra'])[b'lines']
    assert refs[0][0] == b'181-gamedata.quack'
    refs[0] = (sid(GREETING), *refs[0][1:])
    greeting = add(stock[b'181-gamedata.quack'], GREETING, 'KS Bar greeting')
    greeting['string'] = [(b'text0', 'Чего желаешь?'.encode())]
    dict(greeting['extra'])[b'lines'].insert(1, ref(ASK, 0, 0, 0))
    for number, template, name, text, children in [
        (ASK, 11705, 'KS Bar: suggest a cat', 'Давай заведём кота, чтобы избавиться от паразитов.', (OFFER,)),
        (OFFER, 11706, 'KS Bar: Mars offer', 'За 100 кат могу завести кота. Его зовут Марс.', (YES, NO)),
        (YES, 11707, 'KS Bar: hire Mars', 'Хорошо. (100 кат)', ()),
        (NO, 11708, 'KS Bar: decline Mars', 'Давай потом.', ()),
    ]:
        row = add(by_id[sid(template)], number, name)
        assert km.set_campo(row, 'string', 'text0', text)
        row['extra'] = [(b'lines', [ref(child, 0, 0, 0) for child in children])] if children else []
    mod['unknown'] = 11900
    return mod


def assets(workshop, folder):
    meshes = workshop / 'animal' / 'meshes'
    folder.mkdir(parents=True, exist_ok=True)
    for original, target in FILES.items():
        content = (meshes / original).read_bytes()
        if original == 'cat.mesh':
            for previous, current in ((b'cat.skeleton\n', b'ksm.skeleton\n'), (b'SHD_frip\n', b'SHD_mars\n')):
                assert len(previous) == len(current) and content.count(previous) == 1
                content = content.replace(previous, current)
        (folder / target).write_bytes(content)
        print(target, sha256(content).hexdigest())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('vanilla_dir', type=Path)
    parser.add_argument('workshop', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    mod = build(args.source, args.vanilla_dir, args.workshop)
    assets(args.workshop, args.destination.parent / ASSET_DIR)
    km.gravar(args.destination, mod)
    assert km.serializar(km.ler(args.destination)) == args.destination.read_bytes()
