"""KenshiShop 1.1.3 data recipe: the bartender carries the Mars dialogue in data.

Before, Lua attached package 11804 to the bartender at runtime
(addDialoguePackage); after save/load the cat line was gone. The chief keeps
11100 in his own character record (7310) and his menu survives, so the
bartender (7301) now lists 11804 the same way.

Run from the repository root:  python Development/build_1_1_3_hire.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
BARTENDER = b'7301-KenshiShop.mod'
PACKAGE = b'11804-KenshiShop.mod'


def apply(mod):
    for rec in mod['records']:
        if rec['strid'] != BARTENDER:
            continue
        extra = dict(rec['extra'])
        refs = extra[b'dialogue package']
        if any(ref[0] == PACKAGE for ref in refs):
            return False
        refs.append((PACKAGE, 0, 0, 0))
        return True
    raise AssertionError('bartender record missing')


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    changed = apply(mod)
    out = km.serializar(mod)
    assert not apply(km.desserializar(out)), 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: bartender dialogue package 11804 {"added" if changed else "already present"}')


if __name__ == '__main__':
    main()
