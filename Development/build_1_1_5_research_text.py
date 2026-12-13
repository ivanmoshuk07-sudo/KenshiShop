"""KenshiShop 1.1.5-test12 data recipe: current research descriptions.

Research records 200-204 and 207 still carried the 0.3.0-alpha.9 placeholder
'automatic furniture on new construction; no NPC yet.' They now use the same
Russian wording as 205/206 ('Открывает ... на N уровне исследований.').
Only the 'description' string changes; levels, costs and unlocks stay as they are.

Run from the repository root: python Development/build_1_1_5_research_text.py  (idempotent)
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'
ROMAN = {3: 'III', 4: 'IV', 5: 'V'}
TEXT = {
    b'200-KenshiShop.mod': 'Открывает Бар',
    b'201-KenshiShop.mod': 'Открывает Инженерный магазин',
    b'202-KenshiShop.mod': 'Открывает Магазин доспехов',
    b'203-KenshiShop.mod': 'Открывает Оружейный магазин',
    b'204-KenshiShop.mod': 'Открывает Магазин протезов',
    b'207-KenshiShop.mod': 'Открывает Путевую станцию',
}


def apply(mod):
    n = 0
    by = {r['strid']: r for r in mod['records']}
    for sid, head in TEXT.items():
        rec = by[sid]
        assert rec['typecode'] == 21, sid
        level = dict(rec['long'])[b'level']
        value = f'{head} на {ROMAN[level]} уровне исследований.'.encode('utf-8')
        rows = rec['string']
        i = next(i for i, (k, _) in enumerate(rows) if k == b'description')
        if rows[i][1] != value:
            rows[i] = (b'description', value)
            n += 1
    return n


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: research descriptions, {n} values changed')


if __name__ == '__main__':
    main()
