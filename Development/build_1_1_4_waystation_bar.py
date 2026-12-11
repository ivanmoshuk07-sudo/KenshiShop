"""KenshiShop 1.1.4-test6 data recipe: the Waystation is a bar for the game.

313 'KS Waystation: Trader (1)' was cloned from the armour trader and carried
'building designation' 1 (BD_SHOP). Our bar 300 and the vanilla Adventurer
Waystation Bar 44856 use 3 (BD_BAR, KenshiLua EnumsReference). The author's
decision (2026-12-10): 3.

Run from the repository root:  python Development/build_1_1_4_waystation_bar.py
Idempotent.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
TRADER = b'313-KenshiShop.mod'
BD_BAR = 3


def apply(mod):
    for rec in mod['records']:
        if rec['strid'] == TRADER:
            assert km.campo(rec, 'long', 'building designation') is not None
            if km.campo(rec, 'long', 'building designation') == BD_BAR:
                return 0
            km.set_campo(rec, 'long', 'building designation', BD_BAR)
            return 1
    raise AssertionError('313 missing')


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: waystation building designation -> BD_BAR ({n} changed)')


if __name__ == '__main__':
    main()
