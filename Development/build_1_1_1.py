"""KenshiShop 1.1.1 data recipe: vanilla race assets and weapon attachment points.

1. Six races had an empty 'attachment points' file, so sheathed weapons were not
   drawn on the body. Their vanilla counterparts (final value after
   Newwworld.mod and rebirth.mod) use .\\data\\ragdoll\\attachments-weapons.phs:
   Greenlander, Scorchlander, Shek, Hive Worker Drone, Hive Soldier Drone,
   Hive Prince. gamedata.base alone leaves the field empty; the KenshiShop races
   were evidently copied from there.
2. 84 files under KenshiShop/character were byte-identical copies of
   Kenshi/data/character (SHA verified on the author's Kenshi 1.0.65 Steam
   install, 2026-12-08). Records now point at the game's own files; only the
   cat Mars (animals/mars) keeps mod-local assets.

Run from the repository root:  python Development/build_1_1_1.py
Idempotent: a second run changes nothing.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
ATTACH = b'.\\data\\ragdoll\\attachments-weapons.phs'
RACES = {
    b'KS NoSever: Greenlander', b'KS NoSever: Scorchlander', b'KS NoSever: Shek',
    b'KS NoSever: Hive Worker', b'KS NoSever: Hive Soldier', b'KS NoSever: Hive Prince',
}
KEEP = 'animals/mars/'
PREFIXES = ('./mods/kenshishop/character/',)


def remap(value):
    """Return the vanilla path for a mod-local race asset, or None to keep."""
    text = value.decode('latin1')
    norm = text.replace('\\', '/')
    low = norm.lower()
    for prefix in PREFIXES:
        if low.startswith(prefix):
            rest = norm[len(prefix):]
            if rest.lower().startswith(KEEP):
                return None
            return ('.\\data\\character\\' + rest.replace('/', '\\')).encode('latin1')
    return None


def apply(mod):
    attached, remapped = [], []
    for rec in mod['records']:
        if rec.get('typecode') == 7 and rec['name'] in RACES:
            fields = rec['filename']
            for i, (k, v) in enumerate(fields):
                if k == b'attachment points':
                    if v != ATTACH:
                        fields[i] = (k, ATTACH)
                        attached.append(rec['name'].decode())
                    break
            else:
                fields.append((b'attachment points', ATTACH))
                attached.append(rec['name'].decode())
        for section in ('filename', 'string'):
            items = rec.get(section) or []
            for i, (k, v) in enumerate(items):
                new = remap(v)
                if new is not None and new != v:
                    items[i] = (k, new)
                    remapped.append((rec['name'].decode('latin1'), k.decode(), new.decode('latin1')))
    return attached, remapped


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'kenshimod round-trip is not exact; refusing to write'
    attached, remapped = apply(mod)
    out = km.serializar(mod)
    check = km.desserializar(out)
    again, more = apply(check)
    assert not again and not more, 'recipe is not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'attachment points set: {len(attached)} {attached}')
    print(f'asset paths remapped to vanilla: {len(remapped)}')
    for name, key, path in remapped:
        print(f'  {name} / {key} -> {path}')


if __name__ == '__main__':
    main()
