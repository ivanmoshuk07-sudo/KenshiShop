"""KenshiShop 1.1.3 data recipe: remove the pets and the paid extra patrols.

The author's decision (2026-12-08): the cat Mars (bartender order), the dog Bim
(police chief order) and the paid extra patrols (20 000, two per town) are
removed completely, to be rebuilt from scratch later. Everything they used is
kept in Development/Archive/Pets_and_Hire (records as JSON and as a .mod,
Lua code, Mars model files, dialogue texts).

Kept on purpose: the NPC AI packages, including the patrol day/night/rest
packages (11001, 11900-11902, 12100-12106) and the leader character 312, which
the regular police patrol and the AI code still use; the chief dialogue with
losses replacement and the town departure.

Run from the repository root:  python Development/build_1_1_3.py
Idempotent.
"""
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

HIRE = [11000, 11500, 11105, 11400, 11401, 11402]
BIM = list(range(11700, 11709)) + [11813, 11814]
MARS = list(range(11800, 11813)) + [11904, 12000]
REMOVED = {f'{n}-KenshiShop.mod'.encode() for n in HIRE + BIM + MARS}
GREETING = b'11102-KenshiShop.mod'  # chief menu: drop the hire and Bim replies
MOD = ROOT / 'KenshiShop/KenshiShop.mod'
ASSETS = ROOT / 'KenshiShop/character'  # only animals/mars lived here
ARCHIVE = ROOT / 'Development/Archive/Pets_and_Hire'


def apply(mod):
    before = len(mod['records'])
    mod['records'] = [r for r in mod['records'] if r['strid'] not in REMOVED]
    removed = before - len(mod['records'])
    unlinked = 0
    for rec in mod['records']:
        extra = []
        for category, refs in rec['extra']:
            kept = [ref for ref in refs if ref[0] not in REMOVED]
            unlinked += len(refs) - len(kept)
            extra.append((category, kept))
        rec['extra'] = extra
    return removed, unlinked


def main():
    archived = ARCHIVE / 'data/KenshiShop_PetsHire_archive.mod'
    assert archived.exists(), 'archive first: Development/Archive/Pets_and_Hire'
    assert len(km.ler(archived)['records']) == len(REMOVED)
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    removed, unlinked = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == (0, 0), 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: removed {removed} records, unlinked {unlinked} references')
    if ASSETS.exists():
        assert (ARCHIVE / 'assets/character/animals/mars/ksm.mesh').exists()
        shutil.rmtree(ASSETS)
        print('removed KenshiShop/character (Mars model; archived)')


if __name__ == '__main__':
    main()
