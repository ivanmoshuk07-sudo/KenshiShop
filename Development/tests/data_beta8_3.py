"""Audit the new building, its operator and the unchanged beta.8.2 records."""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'Development'))

import kenshimod as km
from build_beta8_3 import (BUILDING, DISPOSE_CORPSE, DUTY, JOE,
                           MARTIAL_ARTS_GEAR, RESEARCH, RESCUE_GOALS,
                           SEARCH_CORPSE, SQUAD, STATS, TRANSIT, sid)
from build_beta8_4 import DESCRIPTION, DUTY_NAME, REPLACED_GOALS, update
from build_beta8_8 import ASK, DOG, DUTY as DOG_DUTY, FOLLOW, NO, OFFER, RACE, SQUAD as DOG_SQUAD, YES
import build_beta8_9 as mars
import build_beta8_11 as passive_mars
import build_beta8_12 as bim
import build_beta8_13 as rounds
import build_beta8_14 as patrols
import build_beta8_15 as rollback
import build_beta8_16 as city_patrol
import build_beta8_17 as no_rescue
import build_beta8_18 as recovery
import build_beta8_19 as no_carry
import build_beta8_20 as bar_rest
import build_beta8_22 as day_hire
import build_1_1_1 as race_assets
import build_1_1_2 as restock
import build_1_1_3_hire as bar_dialogue
import build_1_1_3_cleanup as cleanup
import build_1_1_3_night as night
import build_1_1_3_rest as rest
import build_1_1_3_test18 as test18
import build_1_1_4_catalog as catalog
import build_1_1_4_shackles as shackles
import build_1_1_4_waystation as waystation
import build_1_1_4_waystation_bar as waystation_bar
import build_1_1_4_waystation_pool as waystation_pool
import build_1_1_5_races as races
import build_1_1_5_gorn as gorn
import build_1_1_5_patrol_ai as patrol_ai
import build_1_1_5_research_text as research_text
import copy


def main():
    path = 'KenshiShop/KenshiShop.mod'
    original = subprocess.check_output(['git', 'show', f'v1.0-beta.8.2:{path}'], cwd=ROOT)
    with tempfile.NamedTemporaryFile() as source:
        source.write(original)
        source.flush()
        baseline = km.ler(source.name)

    previous = subprocess.check_output(['git', 'show', f'v1.0-beta.8.11:{path}'], cwd=ROOT)
    with tempfile.NamedTemporaryFile() as source:
        source.write(previous)
        source.flush()
        beta814 = patrols.update(rounds.update(bim.update(km.ler(source.name))))
        beta816 = city_patrol.update(rollback.update(beta814))
        expected = bar_rest.update(no_carry.update(recovery.update(no_rescue.update(beta816))))
        day_hire.update(expected)
        race_assets.apply(expected)
        restock.apply(expected)
        assert bar_dialogue.apply(expected)
        # Historical checks below audit the state before the 1.1.3 cleanup.
        history = copy.deepcopy(expected)
        assert cleanup.apply(expected) == 6
        assert night.apply(expected) == 25
        assert rest.apply(expected) == 3
        assert test18.apply(expected) == 7
        assert catalog.apply(expected) == 5
        assert waystation.apply(expected) == 6
        assert waystation_bar.apply(expected) == 1
        assert waystation_pool.apply(expected) == 2
        assert races.apply(expected) == 5
        assert gorn.apply(expected) == 2
        assert patrol_ai.apply(expected) == 6
        assert research_text.apply(expected) == 6
        assert km.serializar(expected) == (ROOT / path).read_bytes()
        updated = km.ler(source.name)

    current_mod = history
    current = {r['strid']: r for r in current_mod['records']}
    for number, key, priority in ((recovery.SIT, 275, 1), (recovery.WAKE, 257, 2), (recovery.BED, 258, 2)):
        fields = dict(current[sid(number)]['long'])
        assert (fields[b'enum'], fields[b'classification'], fields[b'targeting']) == (key, priority, 0)
    for new, old in ((recovery.DAY, 10004), (recovery.NIGHT, 11001)):
        old_groups = dict(current[sid(old)]['extra'])
        groups = dict(current[sid(new)]['extra'])
        assert groups.keys() == old_groups.keys() == {b'Leader AI Goals', b'Squad AI Goals', b'Squad2 AI Goals'}
        for group, goals in groups.items():
            assert goals == [*old_groups[group], (sid(recovery.WAKE), 0, 24, 0)]
    bar = current[sid(bar_rest.BAR)]
    assert dict(bar['long'])[b'signal func'] == 17 and dict(bar['long'])[b'unloaded func'] == 4
    assert set(bar_rest.BAR_LEADER) <= set(dict(bar['extra'])[b'Leader AI Goals'])
    assert all(job[0] != sid(recovery.SIT) for row in current.values()
               for _, jobs in row['extra'] for job in jobs)
    assert current[sid(recovery.BED_HELPER)]['extra'] == [(b'Leader AI Goals', [(sid(recovery.BED), 0, 24, 0)])]
    rescue_ids = {r['strid'] for r in current.values() if r['typecode'] == 22
                  and dict(r['long']).get(b'enum') in (105, 106, 142, 148)} | {b'51395-rebirth.mod', b'2791-gamedata.base'}
    assert not any(goal[0] in rescue_ids for row in current_mod['records']
                   for category, goals in row['extra'] if b'AI Goals' in category
                   for goal in goals)
    assert sid(11903) not in current
    patrol_baseline = subprocess.check_output(['git', 'show', f'v1.0-beta.8.5:{path}'], cwd=ROOT)
    with tempfile.NamedTemporaryFile() as source:
        source.write(patrol_baseline)
        source.flush()
        previous_patrols = {r['strid']: r for r in no_carry.update(no_rescue.update(km.ler(source.name)))['records']}
    for alias, original_id in ((11900, 10004), (11901, 11001), (11902, 10002)):
        assert current[sid(original_id)] == previous_patrols[sid(original_id)]
        for field in ('extra', 'bool', 'long'):
            assert current[sid(alias)][field] == current[sid(original_id)][field]
    assert current[sid(rollback.MARS_PACKAGE)]['name'] == rollback.MARS_LABEL
    assert current[sid(mars.DUTY)]['name'] == rounds.DUTY_NAME
    goal = (sid(10014), 0, 24, 30)
    for package in (mars.DUTY, rollback.MARS_PACKAGE, city_patrol.MARS):
        assert dict(current[sid(package)]['extra']) == {b'Leader AI Goals': [goal]}
    assert current[sid(city_patrol.MARS)]['name'] == city_patrol.MARS_LABEL
    assert current[sid(city_patrol.JOE)]['name'] == city_patrol.JOE_LABEL
    emergency = dict(current[sid(DUTY)]['extra'])[b'Leader AI Goals']
    assert dict(current[sid(city_patrol.JOE)]['extra']) == {b'Leader AI Goals': [*emergency, goal]}
    previous = subprocess.check_output(['git', 'show', f'v1.0-beta.8.13:{path}'], cwd=ROOT)
    with tempfile.NamedTemporaryFile() as source:
        source.write(previous)
        source.flush()
        previous_mod = no_carry.update(no_rescue.update(km.ler(source.name)))
        race_assets.apply(previous_mod)
        restock.apply(previous_mod)
        bar_dialogue.apply(previous_mod)
    changed = {sid(number) for number in (312, 11900, 11901, 11902, 11903, mars.DUTY, rollback.MARS_PACKAGE,
                                         city_patrol.MARS, city_patrol.JOE, recovery.DAY, recovery.NIGHT,
                                         recovery.SIT, recovery.WAKE, recovery.BED, recovery.BED_HELPER, bar_rest.BAR)}
    assert [r for r in current_mod['records'] if r['strid'] not in changed] == [
        r for r in previous_mod['records'] if r['strid'] not in changed
    ]
    assert dict(current[sid(10014)]['long'])[b'classification'] == 1
    checks = ((FOLLOW, 44, 2), (bim.PATROL, 36, 2), (bim.SCAVENGE, 230, 1))
    for task, enum, priority in checks:
        fields = dict(current[sid(task)]['long'])
        assert fields[b'enum'] == enum and fields[b'classification'] == priority
    goals = dict(current[sid(DOG_DUTY)]['extra'])[b'Leader AI Goals']
    assert current[sid(DOG_DUTY)]['name'] == bim.DUTY_NAME
    assert [(start, end) for ref, start, end, _ in goals if ref == sid(bim.PATROL)] == [(0, 6), (23, 24)]
    race_goals = [ref[0] for ref in dict(current[sid(RACE)]['extra'])[b'AI Goals']]
    assert sid(bim.SCAVENGE) in race_goals and bim.SCAVENGE_VANILLA not in race_goals
    by_id = {r['strid']: r for r in updated['records']}
    assert updated['unknown'] == 11900
    race = by_id[sid(mars.RACE)]
    assert race['typecode'] == 7 and b'AI Goals' not in dict(race['extra'])
    assert dict(race['filename'])[b'male mesh'] == b'./mods/KenshiShop/character/animals/mars/ksm.mesh'
    cat = by_id[sid(mars.CAT)]
    cat_refs = dict(cat['extra'])
    assert cat['name'] == 'Марс'.encode() and cat['typecode'] == 76 and b'death items' not in cat_refs
    assert cat_refs[b'race'] == [(sid(mars.RACE), 100, 0, 0)] and cat_refs[b'animations']
    assert cat_refs[b'weapon'] == [(sid(mars.BITE), 0, 0, 0)]
    assert not dict(by_id[sid(mars.BITE)]['bool'])[b'has collision']
    assert dict(by_id[sid(mars.SQUAD)]['extra'])[b'animals'] == [(sid(mars.CAT), 1, 1, 100)]
    assert by_id[sid(mars.TRANSIT)]['extra'] == []
    assert by_id[sid(mars.DUTY)]['name'] == passive_mars.DUTY_NAME
    assert dict(by_id[sid(mars.DUTY)]['extra']) == {b'Leader AI Goals': [
        (b'1136-gamedata.base', 6, 23, 0),
        (sid(10014), 0, 6, 0),
        (sid(10014), 23, 24, 0),
    ]}
    assert dict(by_id[sid(mars.ROOT)]['extra'])[b'lines'][1][0] == b'12613-gamedata.base'
    assert {r[0] for r in dict(by_id[sid(mars.GREETING)]['extra'])[b'lines']} == {
        b'182-gamedata.quack', sid(mars.ASK), b'184-gamedata.quack',
    }
    assert [r[0] for r in dict(by_id[sid(mars.OFFER)]['extra'])[b'lines']] == [sid(mars.YES), sid(mars.NO)]
    assert b'The Cat Mod' not in (ROOT / path).read_bytes()
    mars_ids = {sid(n) for n in range(mars.RACE, mars.TRANSIT + 1)}
    updated['records'] = [r for r in updated['records'] if r['strid'] not in mars_ids]
    updated['unknown'] = 11800
    assert km.serializar(updated) == subprocess.check_output(['git', 'show', f'v1.0-beta.8.8:{path}'], cwd=ROOT)
    by_id = {r['strid']: r for r in updated['records']}
    assert updated['unknown'] == 11800
    dog = by_id[sid(DOG)]
    assert dog['typecode'] == 76 and dog['name'] == 'Бим'.encode()
    dog_refs = dict(dog['extra'])
    assert b'death items' not in dog_refs and dog_refs[b'race'] == [(sid(RACE), 100, 0, 0)]
    assert dog_refs[b'weapon'] == [(b'3982-gamedata.base', 0, 0, 0)]
    growth = dict(dog['float'])
    assert growth[b'lifespan'] == 40 and round(growth[b'scale min'], 2) == 0.35 and round(growth[b'scale max'], 2) == 0.85
    race = by_id[sid(RACE)]
    assert race['typecode'] == 7 and dict(race['bool'])[b'self healing']
    assert [ref[0] for ref in dict(race['extra'])[b'AI Goals']] == [
        b'43867-gamedata.base', b'64595-rebirth.mod', b'96901-rebirth.mod', b'97082-rebirth.mod', b'97093-rebirth.mod',
    ]
    assert dict(by_id[sid(DOG_SQUAD)]['extra']) == {
        b'faction': [(sid(400), 0, 0, 0)], b'animals': [(sid(DOG), 1, 1, 0)],
    }
    goals = dict(by_id[sid(DOG_DUTY)]['extra'])[b'Leader AI Goals']
    assert (sid(FOLLOW), 6, 23, 0) in goals
    assert [(start, end) for ref, start, end, _ in goals if ref == sid(10014)] == [(0, 6), (23, 24)]
    assert dict(by_id[sid(FOLLOW)]['long']) == {b'classification': 1, b'ending': 0, b'enum': 44, b'targeting': 3}
    for parent, children in ((ASK, [OFFER]), (OFFER, [YES, NO])):
        assert [ref[0] for ref in dict(by_id[sid(parent)]['extra'])[b'lines']] == [sid(child) for child in children]
    replies = dict(by_id[sid(11102)]['extra'])[b'lines']
    replies.remove((sid(ASK), 0, 0, 0))
    new_ids = {sid(n) for n in (RACE, DOG, DOG_SQUAD, DOG_DUTY, FOLLOW, ASK, OFFER, YES, NO)}
    updated['records'] = [r for r in updated['records'] if r['strid'] not in new_ids]
    updated['unknown'] = 11700
    by_id = {r['strid']: r for r in updated['records']}
    skeleton = by_id[sid(7110)]
    assert skeleton['typecode'] == 7 and dict(skeleton['bool'])[b'is robot']
    weather = dict(skeleton['long'])
    assert [weather[b'weather immunity%d' % n] for n in range(4)] == [1, 2, 3, 4]
    for record, category, previous_race in (
        (309, b'race override', b'17946-stick_people.mod'),
        (7309, b'race', b'57778-Newwworld.mod'),
    ):
        refs = dict(by_id[sid(record)]['extra'])[category]
        assert refs == [(sid(7110), 100, 0, 0)]
        refs[0] = (previous_race, 100, 0, 0)

    prior = subprocess.check_output(['git', 'show', f'v1.0-beta.8.3:{path}'], cwd=ROOT)
    with tempfile.NamedTemporaryFile() as source:
        source.write(prior)
        source.flush()
        assert km.serializar(update(km.ler(source.name))) == km.serializar(updated)
    added = {sid(number) for number in (BUILDING, RESEARCH, JOE, SQUAD, DUTY, TRANSIT, STATS)}
    assert updated['description'] == DESCRIPTION and updated['unknown'] == 11700
    assert by_id.keys() - {r['strid'] for r in baseline['records']} == added

    building = by_id[sid(BUILDING)]
    assert building['typecode'] == 0
    assert dict(building['string'])[b'building category'] == b'KenshiShop'
    assert dict(building['long'])[b'power output'] == 0
    assert dict(building['extra'])[b'functionality'] == [(b'4004-gamedata.base', 0, 0, 0)]
    assert dict(building['extra'])[b'construction'] == [(b'42159-gamedata.base', 8, 0, 0)]
    assert dict(building['extra'])[b'parts'] == [(b'3964-gamedata.base', 0, 100, 0), (b'3971-gamedata.base', 0, 100, 0)]

    research = by_id[sid(RESEARCH)]
    assert research['typecode'] == 21 and dict(research['long'])[b'level'] == 4
    assert not dict(research['bool'])[b'blueprint only']
    assert dict(research['extra'])[b'requirements'] == [(b'2091-gamedata.base', 0, 0, 0)]
    assert dict(research['extra'])[b'enable buildings'] == [(sid(BUILDING), 0, 0, 0)]

    squad = by_id[sid(SQUAD)]
    squad_refs = dict(squad['extra'])
    assert squad['typecode'] == 52 and dict(squad['bool'])[b'dont multiply']
    assert squad_refs[b'leader'] == [(sid(JOE), 1, 0, 0)] and not squad_refs.get(b'squad')
    assert squad_refs[b'faction'] == [(sid(400), 0, 0, 0)]
    assert squad_refs[b'race override'] == [(sid(7101), 100, 0, 0)]
    assert squad_refs[b'AI packages'] == [(sid(TRANSIT), 0, 0, 0)]
    joe = by_id[sid(JOE)]
    guard = by_id[sid(7302)]
    assert joe['name'] == 'Могильщик Джо'.encode()
    stats = dict(joe['long'])
    gear = dict(joe['extra'])
    assert joe['typecode'] == 1 and not dict(joe['bool'])[b'unique'] and not dict(joe['bool'])[b'named']
    assert stats[b'combat stats'] == dict(guard['long'])[b'combat stats'] == stats[b'unarmed stats'] == 35
    assert not gear.get(b'weapons') and not gear.get(b'weapon level')
    assert [ref[0] for ref in gear[b'clothing']] == list(MARTIAL_ARTS_GEAR)
    assert gear[b'inventory'] == dict(guard['extra'])[b'inventory']
    assert gear[b'stats'] == [(sid(STATS), 0, 100, 0)]
    skills = dict(by_id[sid(STATS)]['float'])
    assert skills[b'dodge'] == skills[b'unarmed'] == 35

    assert by_id[sid(DUTY)]['name'] == DUTY_NAME
    for category, goals in by_id[sid(DUTY)]['extra']:
        assert b'AI Goals' in category
        assert REPLACED_GOALS.isdisjoint(goal[0] for goal in goals)
        assert {b'1360-gamedata.base', sid(7603), b'2825-gamedata.base', b'1535072-rebirth.mod'} <= {
            goal[0] for goal in goals
        }
        assert not any(goal[0] in RESCUE_GOALS for goal in goals)
    for _, goals in by_id[sid(TRANSIT)]['extra']:
        assert not any(goal[0] in RESCUE_GOALS | {DISPOSE_CORPSE[0], SEARCH_CORPSE[0]} for goal in goals)

    for task, priority in ((7603, 3), (10005, 2), (10006, 2), (10014, 1), (10015, 1)):
        assert dict(by_id[sid(task)]['long'])[b'classification'] == priority
    for package, hours in ((10004, [(6, 23)]), (11001, [(0, 6), (23, 24)])):
        for group, goals in by_id[sid(package)]['extra']:
            assert {b'1360-gamedata.base', sid(7603), b'2825-gamedata.base',
                    b'1535072-rebirth.mod', *RESCUE_GOALS} <= {g[0] for g in goals}
            patrol_task = sid(10014 if group == b'Leader AI Goals' else 10015)
            assert [(start, end) for task, start, end, _ in goals if task == patrol_task] == hours

    updated['records'] = [r for r in updated['records'] if r['strid'] not in added]
    updated['description'], updated['unknown'] = baseline['description'], baseline['unknown']
    assert km.serializar(updated) == original
    compat = 'KenshiShop_LegendaryCompat/KenshiShop_LegendaryCompat.mod'
    compat_mod = km.desserializar(subprocess.check_output(
        ['git', 'show', f'v1.0-beta.8.2:{compat}'], cwd=ROOT))
    assert shackles.apply(compat_mod) == 1
    assert (ROOT / compat).read_bytes() == km.serializar(compat_mod)
    print('PASS removed rescue search; preserved Mars and Joe patrols, protection, medicine and other FCS records.')


if __name__ == '__main__':
    main()
