# KenshiShopNative — SDK-модуль, GPL-3.0

Модуль загружается `package.loadlib` из `KenshiShop/native`. Используются уже установленные KenshiLua SDK ABI v1 и KenshiLib. Подмена оригинальных DLL и изменение RE_Kenshi.json не требуются.

`createNode` сохраняет реализацию alpha.89: вызов публичного RootObjectFactory.createLocationNode и обёртка результата через SDK как RootObject. Начиная с alpha.91, `protectLimbs` / `unprotectLimbs` добавляют адресную регистрацию MedicalSystem 14 кастомных рас. Точные stringID проверяет Lua, C++ дополнительно проверяет белый список. MedicalSystem.amputate/crushLimb блокируются только для зарегистрированных объектов и четырёх допустимых enum конечностей; остальные вызовы передаются исходной функции. Деструктор и notifyRaceChange удаляют регистрацию. Нативные перехватчики работают без Lua, под SRW-блокировкой; модуль закреплён в процессе, реестр живёт до выхода процесса. Не изменяются здоровье, медицинские части, повреждения или ИИ.

Все игровые функции берутся через GetProcAddress из KenshiLib.dll; их настоящие адреса — через GetRealAddress. Перехватчики устанавливает KenshiLib.AddHook (MinHookEx). Смещения полей/игровые RVA не зашиты. Дополнительные API при старом DLL возвращают явную ошибку, а не успех.

SDK-заголовок из Genpretz/KenshiLua, commit `53a7e4d1dc544a6b51872d03990f97af5dded94e`, ABI v1 — 328 байт. Сборка из x64 Native Tools Command Prompt (папка вывода должна существовать):

```
cl /nologo /LD /MT /EHsc /std:c++17 /O2 /W4 /WX /DNDEBUG Development\NativeBridge\KenshiShopNative.cpp /link /OUT:KenshiShop\native\KenshiShopNative.dll
```

Используется статический CRT; DLL импортирует только KERNEL32.dll. Workflow `.github/workflows/native-bridge.yml` выполняет Windows ABI probe с отдельными тестовыми KenshiLua/KenshiLib DLL. Он проверяет исходную фабрику узлов, новое ограничение по расам, подавление четырёх конечностей, передачу обычных вызовов и очистку реестра. Тестовые DLL в мод не попадают; игровое поведение эти тесты не имитируют и не сертифицируют.

Хеши DLL и исходников alpha.91 записаны в Development/History/references/native_no_sever91.json. Проверки History/tests/data89, data90 и data91 относятся к соответствующим историческим бинарным файлам.

## 1.0 beta

В beta.8.8 `dogProtectionReady` проверяет адреса и фактическую инструкцию чтения флага смерти. `protectDog` регистрирует медицинский объект Бима. Нативные вызовы обрабатывают смертельный исход, объявление смерти и поедание. Деструктор и смена расы очищают регистрацию. Остальные персонажи проходят обычные нативные вызовы.

DLL beta.8.8 собрана из `36a2c5c`. Windows-проверка покрывает нокаут, смертельные исходы, поедание, очистку регистрации и передачу вызовов для остальных NPC. SHA-256 DLL `28b369b02a4f4a15ef200acc5ddda209446f8fb3ef35fb1207ad99ea02d63a96`. [Сборка и проверка](https://github.com/ivanmoshuk07-sudo/KenshiShop/actions/runs/46652605767)

В beta.8.9 защита также принимает расу Марса `11800-KenshiShop.mod`. Признак `petProtectionABI=2` позволяет проверить поддержку до оплаты. DLL собрана из `679e2bc`. SHA-256 `82eb07ac6d9cd6b0227e2f3f715c8583fb78646cc3e19bb9ad50f42708123001`. [Сборка и проверка](https://github.com/ivanmoshuk07-sudo/KenshiShop/actions/runs/46702598712)
