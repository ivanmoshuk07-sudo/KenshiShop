"""KenshiShop 1.1.3 data recipe: drop records nothing references.

The old chief reply 11104 'replace one' (replaced by the casualty list).

Rescue/carry goals removed from every package in beta.8.17-8.19 (9005, 9006,
10005, 10006) and the tavern 'sit around' goal replaced in beta.8.18 (12102).
No package, race or Lua file names them. Legacy AI packages (KS82-KS90, KSB2,
Native, carry continuation 9007/10007) stay: old saves can still hold them.

Run from the repository root:  python Development/build_1_1_3_cleanup.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
UNUSED = {f'{n}-KenshiShop.mod'.encode() for n in (11104, 9005, 9006, 10005, 10006, 12102)}


def apply(mod):
    for rec in mod['records']:
        for _, refs in rec['extra']:
            assert not any(ref[0] in UNUSED for ref in refs), rec['strid']
    before = len(mod['records'])
    mod['records'] = [r for r in mod['records'] if r['strid'] not in UNUSED]
    return before - len(mod['records'])


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    removed = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: removed {removed} unreferenced records')


if __name__ == '__main__':
    main()
