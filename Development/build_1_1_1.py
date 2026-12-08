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
3. The same six races kept other stale gamedata.base values that the game's
   later data files (Newwworld.mod, rebirth.mod) corrected. Synced to the final
   vanilla values: part map (.dds that does not exist -> vanilla .png; the game
   logged 'Cannot locate resource MaleMask_Default.dds'), Hive body mask
   (vanilla: none), Greenlander/Scorchlander flayed textures, hull size Y,
   pathfind footprint radius, water avoidance and sounds. Gameplay values
   (stats, anatomy, limbs, AI goals, heads, prices) are deliberately untouched.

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
HUMAN_PART_MAP = {
    b'part map female': b'.\\data\\character\\skins\\masks\\FemaleMask_Default.png',
    b'part map male': b'.\\data\\character\\skins\\masks\\MaleMask_Default.png',
}
FLAYED = {
    b'flayed normal female': b'.\\data\\character\\skins\\human_female\\Human Female Flayed_NML_HI.dds',
    b'flayed normal male': b'.\\data\\character\\skins\\human_male\\Human Male Flayed_NML_HI.dds',
    b'flayed texture female': b'.\\data\\character\\skins\\human_female\\Human Female Flayed_DIF_HI.dds',
    b'flayed texture male': b'.\\data\\character\\skins\\human_male\\Human Male Flayed_DIF_HI.dds',
}
NO_BODY_MASK = {b'body mask female': b'', b'body mask male': b''}
# Final vanilla values (gamedata.base + Newwworld.mod + rebirth.mod, Kenshi 1.0.65).
VANILLA = {
    b'KS NoSever: Greenlander': ({**HUMAN_PART_MAP, **FLAYED}, 6.0, 0),
    b'KS NoSever: Scorchlander': ({**HUMAN_PART_MAP, **FLAYED}, 4.0, 0),
    b'KS NoSever: Shek': (HUMAN_PART_MAP, 10.0, 1),
    b'KS NoSever: Hive Worker': ({**HUMAN_PART_MAP, **NO_BODY_MASK}, 5.0, 2),
    b'KS NoSever: Hive Soldier': ({**HUMAN_PART_MAP, **NO_BODY_MASK}, 5.0, 2),
    b'KS NoSever: Hive Prince': ({**HUMAN_PART_MAP, **NO_BODY_MASK}, 8.0, 2),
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


def put(rec, section, key, value, changed):
    items = rec[section]
    for i, (k, v) in enumerate(items):
        if k == key:
            if v != value:
                items[i] = (k, value)
                changed.append((rec['name'].decode(), key.decode()))
            return
    items.append((key, value))
    changed.append((rec['name'].decode(), key.decode()))


def sync_vanilla(rec, changed):
    files, water, sounds = VANILLA[rec['name']]
    for key, value in files.items():
        put(rec, 'filename', key, value, changed)
    put(rec, 'float', b'hull size Y', 17.0, changed)
    put(rec, 'float', b'pathfind footprint radius', 4.0, changed)
    put(rec, 'float', b'water avoidance', water, changed)
    put(rec, 'long', b'sounds', sounds, changed)


def apply(mod):
    attached, remapped, synced = [], [], []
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
            sync_vanilla(rec, synced)
        for section in ('filename', 'string'):
            items = rec.get(section) or []
            for i, (k, v) in enumerate(items):
                new = remap(v)
                if new is not None and new != v:
                    items[i] = (k, new)
                    remapped.append((rec['name'].decode('latin1'), k.decode(), new.decode('latin1')))
    return attached, remapped, synced


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'kenshimod round-trip is not exact; refusing to write'
    attached, remapped, synced = apply(mod)
    out = km.serializar(mod)
    check = km.desserializar(out)
    assert not any(apply(check)), 'recipe is not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'attachment points set: {len(attached)} {attached}')
    print(f'race fields synced to vanilla: {len(synced)}')
    for name, key in synced:
        print(f'  {name} / {key}')
    print(f'asset paths remapped to vanilla: {len(remapped)}')
    for name, key, path in remapped:
        print(f'  {name} / {key} -> {path}')


if __name__ == '__main__':
    main()
