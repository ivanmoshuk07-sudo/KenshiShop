# Development

Робочі файли для розробки KenshiShop. У гру з цієї папки потрапляє лише `NativeBridge/` (вихідники DLL, вимога GPL-3.0).

## Що тут лежить

| Шлях | Призначення |
|---|---|
| `NativeBridge/` | Вихідники `KenshiShopNative.dll`, SDK-заголовок KenshiLua, ABI-проби, ліцензія. Збирається workflow `native-bridge.yml`. |
| `kenshimod.py` | Читання/запис `.mod`-файлів (з [kenshi-modkit](https://github.com/LucasSKrewer/kenshi-modkit), MIT — `MODKIT_LICENSE.txt`). |
| `build_beta8_*.py` | Рецепти змін даних `.mod` beta.8.3–beta.8.22. Тест `tests/data_beta8_3.py` імпортує з них ID записів і очікувані значення, тому вони потрібні. |
| `tests/*.lua` | Поведінкові тести Lua на імітації ігрового API. |
| `tests/data_beta8_3.py` | Перевірка даних `KenshiShop.mod` (крематорій, Джо, Марс, Бім, патрулі). |
| `tests/beta1.py` | Перевірка готового архіву релізу. |
| `History/` | Архів: рецепти й перевірки alpha.81–beta.8.2, довідкові JSON, старий README. Не запускаються. |

## Запуск перевірок

Lua 5.3+ (`lua5.4` або `texlua`). У грі працює LuaJIT (Lua 5.1), тож тести не ловлять різниці між версіями мови.

```
for t in Development/tests/*.lua; do lua5.4 "$t" KenshiShop/scripts || echo "FAIL $t"; done
python Development/tests/data_beta8_3.py
python Development/tests/beta1.py dist/KenshiShop_<версія>_FULL.zip
```

`data_beta8_3.py` бере старі версії `.mod` з git-тегів `v1.0-beta.8.2` і `v1.0-beta.8.11`, тому потрібен клон з тегами.

Тести використовують імітацію рушія. Вони не перевіряють справжній ШІ гри і ABI DLL — це видно лише в грі.

## Реліз

Тег `v*` запускає `.github/workflows/release.yml`: тести → `tools/package_release.py` → `KenshiShop_<версія>_FULL.zip` + `SHA256SUMS.txt`.
