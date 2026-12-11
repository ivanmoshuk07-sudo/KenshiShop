"""KenshiShop 1.1.3-test18 data recipe: records as delivered in test18.

test14-test18 were built outside this repository (KenshiShop_1.1.3-test18-
scanLimit_FULL.zip) and imported unchanged in commit f8d954f. This recipe
reproduces their KenshiShop.mod changes so the data chain in
tests/data_beta8_3.py matches the shipped file again:
  - 7301 bartender: one dialogue package, 11804 (vanilla 2794 'shopkeep'
    dialogs copied, trade replaced by 11805/11815, inherits 3137);
  - 11804/11805/11806 and new 11815 'KS Bar: native trade choice';
  - 11703 Bim: night goal 11814 back to two windows (0-6, 23-24);
  - 12106: tower rest from test13 reverted (1136 -> 14543, task 214).

Run from the repository root:  python Development/build_1_1_3_test18.py
Idempotent.
"""
import copy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Development'))
import kenshimod as km  # noqa: E402

MOD = ROOT / 'KenshiShop/KenshiShop.mod'

RECORDS = [{'instance_count': 0,
  'typecode': 1,
  'id': 0,
  'name': b'\xd0\x91\xd0\xb0\xd1\x80\xd0\xbc\xd0\xb5\xd0\xbd',
  'strid': b'7301-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [(b'assigns bounties', 0),
           (b'dumb', 0),
           (b'is trader', 1),
           (b'named', 0),
           (b'shaved', 0),
           (b'unique', 0),
           (b'wears uniform', 0)],
  'float': [(b'faction importance', 0.4000000059604645), (b'money item prob', 0.0)],
  'long': [(b'armour grade', 1),
           (b'armour upgrade chance', 5),
           (b'bounty amount', 0),
           (b'bounty amount fuzz', 0),
           (b'bounty chance', 0),
           (b'combat stats', 15),
           (b'female chance', 35),
           (b'money item max', 0),
           (b'money item min', 0),
           (b'money max', 200),
           (b'money min', 0),
           (b'NPC class', 3),
           (b'ranged stats', 0),
           (b'slave', 0),
           (b'stats randomise', 5),
           (b'stealth stats', 0),
           (b'strength', 0),
           (b'unarmed stats', 0),
           (b'wages', 1000)],
  'vec3': [],
  'vec4': [],
  'string': [],
  'filename': [(b'body', b''), (b'mesh', b'')],
  'extra': [(b'clothing', [(b'551-gamedata.base', 1, 100, 0), (b'2163-gamedata.base', 1, 100, 0)]),
            (b'dialogue package', [(b'11804-KenshiShop.mod', 0, 100, 0)]),
            (b'inventory', [(b'209-gamedata.base', 0, 100, 0), (b'515-gamedata.base', 0, 100, 0)]),
            (b'stats', [(b'107-gamedata.quack', 0, 100, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 72,
  'id': 11703,
  'name': b'KS Bim chief and town',
  'strid': b'11703-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [(b'clears existing jobs', 0)],
  'float': [],
  'long': [(b'signal func', 0), (b'unloaded func', 5), (b'clears existing jobs', 0)],
  'vec3': [],
  'vec4': [],
  'string': [],
  'filename': [],
  'extra': [(b'Leader AI Goals',
             [(b'2825-gamedata.base', 0, 24, 0),
              (b'1535072-rebirth.mod', 0, 24, 0),
              (b'11704-KenshiShop.mod', 6, 23, 0),
              (b'11814-KenshiShop.mod', 0, 6, 0),
              (b'11814-KenshiShop.mod', 23, 24, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 73,
  'id': 11804,
  'name': b'KS Bar services dialogue package',
  'strid': b'11804-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [],
  'float': [],
  'long': [],
  'vec3': [],
  'vec4': [],
  'string': [],
  'filename': [],
  'extra': [(b'dialogs',
             [(b'11805-KenshiShop.mod', 1, 0, 0),
              (b'3111-gamedata.base', 9, 0, 0),
              (b'3197-gamedata.base', 3, 0, 0),
              (b'3433-dialogue-01.mod', 8, 0, 0),
              (b'12610-gamedata.base', 43, 0, 0)]),
            (b'inheritsFrom', [(b'3137-gamedata.base', 0, 0, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 18,
  'id': 11805,
  'name': b'KS Bar trade and Mars',
  'strid': b'11805-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [(b'for enemies', 0), (b'locked', 0), (b'monologue', 0), (b'one at a time', 0)],
  'float': [(b'chance permanent', 100.0), (b'chance temporary', 100.0)],
  'long': [(b'repetition limit', 0), (b'score bonus', 1), (b'target is type', 0)],
  'vec3': [],
  'vec4': [],
  'string': [],
  'filename': [],
  'extra': [(b'lines', [(b'11806-KenshiShop.mod', 100, 0, 0), (b'12613-gamedata.base', 0, 0, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 19,
  'id': 11806,
  'name': b'KS Bar greeting',
  'strid': b'11806-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [],
  'float': [(b'chance permanent', 100.0), (b'chance temporary', 100.0)],
  'long': [(b'repetition limit', 0), (b'score bonus', 0), (b'speaker', 0), (b'target is type', 0)],
  'vec3': [],
  'vec4': [],
  'string': [(b'text0',
              b'\xd0\xa7\xd0\xb5\xd0\xb3\xd0\xbe \xd0\xb6\xd0\xb5\xd0\xbb\xd0\xb0\xd0\xb5\xd1\x88\xd1\x8c?')],
  'filename': [],
  'extra': [(b'lines',
             [(b'11815-KenshiShop.mod', 0, 0, 0),
              (b'11807-KenshiShop.mod', 0, 0, 0),
              (b'184-gamedata.quack', 0, 0, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 72,
  'id': 12106,
  'name': b'KS Patrol hang out in a bar',
  'strid': b'12106-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [(b'clears existing jobs', 0)],
  'float': [],
  'long': [(b'signal func', 17), (b'unloaded func', 4), (b'clears existing jobs', 0)],
  'vec3': [],
  'vec4': [],
  'string': [],
  'filename': [],
  'extra': [(b'Leader AI Goals',
             [(b'1360-gamedata.base', 0, 24, 0),
              (b'7603-KenshiShop.mod', 0, 24, 0),
              (b'2825-gamedata.base', 0, 24, 0),
              (b'1535072-rebirth.mod', 0, 24, 0),
              (b'12103-KenshiShop.mod', 0, 24, 0),
              (b'57336-__dont commit.mod', 0, 24, 3),
              (b'14543-gamedata.base', 0, 24, 0),
              (b'62008-rebirth.mod', 0, 24, 0),
              (b'969-gamedata.base', 0, 24, 50)]),
            (b'Squad AI Goals',
             [(b'1360-gamedata.base', 0, 24, 0),
              (b'7603-KenshiShop.mod', 0, 24, 0),
              (b'2825-gamedata.base', 0, 24, 0),
              (b'1535072-rebirth.mod', 0, 24, 0),
              (b'12103-KenshiShop.mod', 0, 24, 0),
              (b'1166-gamedata.base', 0, 24, 0),
              (b'14543-gamedata.base', 0, 24, 0)]),
            (b'Squad2 AI Goals',
             [(b'1360-gamedata.base', 0, 24, 0),
              (b'7603-KenshiShop.mod', 0, 24, 0),
              (b'2825-gamedata.base', 0, 24, 0),
              (b'1535072-rebirth.mod', 0, 24, 0),
              (b'12103-KenshiShop.mod', 0, 24, 0),
              (b'1166-gamedata.base', 0, 24, 0),
              (b'14543-gamedata.base', 0, 24, 0)]),
            (b'Slave AI Goals', [(b'3394-gamedata.base', 0, 24, 0)])],
  'instances': []},
 {'instance_count': 0,
  'typecode': 19,
  'id': 11815,
  'name': b'KS Bar: native trade choice',
  'strid': b'11815-KenshiShop.mod',
  'mod_data_type': 16,
  'bool': [],
  'float': [(b'chance permanent', 100.0), (b'chance temporary', 100.0)],
  'long': [(b'repetition limit', 0), (b'score bonus', 0), (b'speaker', 2), (b'target is type', 0)],
  'vec3': [],
  'vec4': [],
  'string': [(b'text0', b"Show me what you've got."), (b'text1', b'')],
  'filename': [],
  'extra': [(b'effects', [(b'183-gamedata.quack', 0, 0, 0), (b'3153-gamedata.base', 0, 0, 0)]),
            (b'conditions', [(b'3135-gamedata.base', 0, 0, 0)])],
  'instances': []}]


def apply(mod):
    """Replace/append the test18 records. Returns the number changed."""
    index = {r['strid']: i for i, r in enumerate(mod['records'])}
    changed = 0
    for rec in RECORDS:
        i = index.get(rec['strid'])
        if i is None:
            mod['records'].append(copy.deepcopy(rec))
            changed += 1
        elif mod['records'][i] != rec:
            mod['records'][i] = copy.deepcopy(rec)
            changed += 1
    mod['record_count'] = len(mod['records'])
    return changed


def main():
    data = MOD.read_bytes()
    mod = km.desserializar(data)
    assert km.serializar(mod) == data, 'round-trip not exact'
    n = apply(mod)
    out = km.serializar(mod)
    assert apply(km.desserializar(out)) == 0, 'not idempotent'
    if out != data:
        MOD.write_bytes(out)
    print(f'{MOD.name}: test18 records applied ({n} changed)')


if __name__ == '__main__':
    main()
