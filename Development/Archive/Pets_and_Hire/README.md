# Архів: кіт Марс, костепес Бім, найм додаткових патрулів

> 1.1.3-test10: повернуто в мод (гілка `feat/1.1.3-hire-v2`); архів лишається як знімок стану test8.

Прибрано з мода в 1.1.3 (рішення автора, 08.12.2026), щоб згодом зробити заново з нуля.
Стан коду перед видаленням: коміт `03ade218` (гілка `fix/1.1.3-load-order`, 1.1.3-test8).
Скрипт видалення: `Development/build_1_1_3.py`.

## Що тут лежить

| Шлях | Вміст |
|---|---|
| `data/records.json` | усі 32 видалені записи `KenshiShop.mod` повністю (поля, посилання, тексти) + запис 11102 (меню начальника) у стані до видалення |
| `data/KenshiShop_PetsHire_archive.mod` | ті самі 32 записи окремим `.mod` (відкривається у FCS; без основного мода посилання на 312, 400, 7101… не розв'язуються) |
| `data/summary.json` | короткий перелік: ID, тип, назва, група, тексти реплік, посилання |
| `assets/character/animals/mars/` | модель Марса: `ksm.mesh`, `ksm.skeleton`, текстури `ksm_albedo.dds`, `ksm_normal.dds`; `ART_MARS.md` — опис |
| `lua/` | повні копії Lua-файлів на момент видалення (Services, Dialogue, Roster, Config, Residence, Transport, HomeAssignment, Controller, RoleAI, NativeBridge, PostAudit, PostDuty, NativeNodes, Duty, консоль) |
| `tests/` | тести, що перевіряли ці функції (police_services, police_dialogue, residence, police_roster, service86 тощо) |
| `native/DogProtection.h` | нативний захист тварин; він досі зібраний у `KenshiShopNative.dll` і лежить у `Development/NativeBridge` (DLL не перезбиралась) |

## Записи (`KenshiShop.mod`)

**Найм патрулів (20 000, до двох на місто)**
- 11000 шаблон загону «hired night patrol (3)»; 11500 «Hired tower guards» (лідер 312, раси 7101–7117, фракція 400, AI 7604)
- 11105 «Мне нужен дополнительный отряд.» → 11400 пропозиція → 11401 «Да, нанять за 20 000 кат.» / 11402 «Нет, передумал.»
- Залишено в моді (це ІІ, ним користуються й інші): 11001 «KSB3 Hired night patrol», 11900–11902, 12100–12106 (нічний патруль 12101), лідер 312.

**Бім**
- 11700 раса «KS Bonedog», 11701 персонаж «Бим», 11702 шаблон загону
- 11703 AI-пакет «KS Bim chief and town» (цілі 11704 «follows chief», 11814 «patrol town»), 11813 «idle scavenging» (ціль раси)
- 11705 «Что-то тебе одиноко.» → 11706 «Да, скучно стоять одному. Может, купим щенка? Его зовут Бим. Стоит 100 кат.» → 11707 «Давай! (100 кат)» / 11708 «Фу, нет.»

**Марс**
- 11800 раса «KS Mars Cat», 11801 персонаж «Марс», 11811 «harmless bite» (зброя), 11802 шаблон загону
- AI-пакети: 11812 «Mars delivery», 11803 «bar rounds», 11904 «bar and city patrol», 12000 «KS Mars town patrol» (останній робочий)
- Діалог бармена: пакет 11804 → корінь 11805 (умови як у ванільного торговця 161) → 11806 «Чего желаешь?» (182, 11807, 184)
  → 11807 «Давай заведём кота, чтобы избавиться от паразитов.» → 11808 «За 100 кат могу завести кота. Его зовут Марс.»
  → 11809 «Хорошо. (100 кат)» / 11810 «Давай потом.»

## Як воно було зв'язане в коді (коротко)

- `Config.lua`: `pets={dog,cat}`, шаблони 11000/11500/11702/11802 з `serviceHired`/`pet`, `forHire(number)` (номер 1 нічний, 2 денний).
- `Dialogue.lua`: діалог начальника (рядки HIRE/DOG) і окремий режим бармена (BAR_*/CAT); пакет 11804 бармену чіплявся з Lua (`attach`).
- `Services/init.lua`: `hireOffer`/`dogOffer`/`catOffer` → `request('hire'|'dog'|'cat')` → `process` → `hire()`
  (оплата `Orders.pay`, спавн `Transport.spawn`, реєстрація `registerHire`/`finishHired`, окремий `Controller.new` на кожен оплачений загін,
  `hiredDuty` закриває замовлення, коли загін на службі). Перевірка тварин: `petAvailable` → `Roster.hiredInTown`.
  Захист тварин: `NativeBridge.protectDog` (DLL) і хук `Character::_NV_loadFromSerialisePostCreationStage`.
- `Roster.lua`: `hiredInTown`, `catPlatoons`, `matchCat`, `config()` для оплачених загонів.
- `RoleAI.lua`: пакети 11703 (Бім) і 12000 (Марс); Марс пасивний (`ensurePassive`, функція лишилась у моді); Бім прив'язувався до начальника (`bindChief`).
- `Residence/Transport/HomeAssignment` (лише 1.1.3-test2…8): тварини як бродячий загін (`SQ_ROAMING`), щоб не займати слот «жителя» будівлі.
- Загальні механізми оплачених загонів у `Controller`, `NativeNodes`, `PostDuty`, `PostAudit`, `RoleAI` (`serviceHired`, `patrolNight`) залишено в моді: це ІІ, тести `police_patrol` їх і далі перевіряють.

## Відомі проблеми на момент видалення

- Замовлення тварин не працювало. У `KenshiLua.log`: `'Dialogue::_doActions' was raised on a game worker thread ... none is registered`
  (KenshiLua 0.3.13: подія з фонового потоку не викликає звичайні обробники; див. `docs/CallbacksReference.md`, розділ Threading).
- Рядок про кота зникав після збереження і завантаження.
- Збережений Марс займав слот «жителя» бару замість бармена (1.1.3-test1…8 це обходили).
