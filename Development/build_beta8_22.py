"""Equip the shared patrol character used by the regular and both hired squads."""
from build_beta8_3 import sid


def update(mod):
    patrol = next(row for row in mod['records'] if row['strid'] == sid(312))
    weapons = dict(patrol['extra'])[b'weapons']
    weapons[:] = [(b'922-gamedata.base', 1, 1, 100), (b'476-gamedata.base', 1, 0, 100)]
    mod['description'] = b'KenshiShop 1.0 beta.8.22: day patrol hire and patrol weapons.'
    return mod
