# PryanikQuestROOT

Автоматический runtime-root для **Meta Quest 3S** по проводу (USB) или Wi-Fi.

> ⚠️ **Поддерживается ТОЛЬКО эта версия** (скрипт проверяет её перед запуском и откажется работать на другой):
> - Устройство: **Meta Quest 3S** (`ro.product.device = panther`)
> - Сборка: **4183210031400610** (`ro.build.version.incremental`)
> - Ядро: **5.10.252-ge3ce31dc3774** (`uname -r`)
>
> Никакие другие устройства и версии прошивки не поддерживаются.

## Что внутри

| Файл | Назначение |
|---|---|
| `root.bat` | Запуск в один клик: меню `1` — USB, `2` — Wi-Fi (ввод IP) |
| `root.ps1` | Вся логика: проверка версии, KASLR-проба, запуск эксплойта, проверка root |
| `scripts.bat` | Меню-лаунчер для скриптов из `scripts/` (запуск по adb) |
| `scripts/led_rgb.sh` | Переливает все цвета RGB на LED-индикаторах шлема |
| `payload/` | 13 файлов эксплойта KukiMisu (BUFFTER): `wq7x_kprobe`, `wq7x_run`, `session.sh`, `singularity_magisk.sh`, `guard.sh`, `singularity-Magisk.apk` и др. |
| `docs/KUKIMISU_REVERSAL.md` | Разбор KukiMisu |
| `docs/RootFlow.java` | Оригинальная логика запуска (декомпиляция) |
| `docs/KukiMisu-reversed.zip` | Архив реверса KukiMisu |

## Как это работает

1. **Проверка версии** — устройство `panther`, сборка `4183210031400610`, ядро `5.10.252-ge3ce31dc3774`. Если не совпадает — скрипт останавливается.
2. Проверка, что root ещё не активен и на этой загрузке попыток не было (одна попытка на boot).
3. Копирование payload в `/data/local/tmp` на шлеме, проверка SHA-256 всех 13 файлов.
4. Проба `wq7x_kprobe` → WARNING `process_preds+0x6c8` в kernel-логе → вычисление KASLR-слайда (`x28 − 0xffffffc009edf178`).
5. Запуск `wq7x_run` (SO_REUSEPORT UAF) → uid 0 → `session.sh` → Singularity Magisk (runtime, без записи разделов).
6. Проверка результата: `su -c id` = `uid=0(root)`, `magiskd` запущен, SELinux `Permissive`, `ROOTBEER_RESULT=1`.

## Требования

- Windows 10/11, PowerShell 5.1+
- Android Platform Tools (`adb.exe`): в `PATH`, либо папка `platform-tools` рядом с `root.bat`
- На шлеме: включён режим разработчика и отладка по USB, в окне «Allow USB debugging» нажать «Разрешить»
- Для Wi-Fi: включена беспроводная отладка (Wireless ADB), шлем и ПК в одной сети. Порт по умолчанию — `5555`.

## Использование

1. Запустите `root.bat`.
2. `1` + Enter — root по проводу (USB).
3. `2` + Enter — root по Wi-Fi, затем введите IP шлема (например `192.168.1.50`, порт `5555` подставится сам).
4. Дождитесь окончания (до 15 минут, не отключайте шлем).

## Скрипты (`scripts.bat` + `scripts/`)

- `scripts.bat` — меню: показывает все `.sh` из `scripts/`, копирует выбранный в `/data/local/tmp/` на шлеме и запускает (через `su`, если root активен, иначе от `adb shell`). Шлем ищется автоматически среди подключённых `adb devices`.
- `scripts/led_rgb.sh` — перебор всех цветов RGB на LED-индикаторах: сам находит RGB-каналы (`red`/`green`/`blue`) в `/sys/class/leds` (если групп несколько — меняют цвет все сразу), гонит полный круг оттенков `красный → жёлтый → зелёный → голубой → синий → пурпурный → красный` и гасит индикаторы при выходе.
  - Запуск: `scripts.bat` → `1`, либо вручную `adb push scripts/led_rgb.sh /data/local/tmp/` и `adb shell su -c sh /data/local/tmp/led_rgb.sh`.
  - Остановка — `Ctrl+C`.
  - Переменные: `LED_DELAY` (пауза между кадрами, сек), `LED_STEP` (шаг по палитре), `LED_ONCE=1` (один круг и выход), `LED_TRACE=1`.
  - Нужен активный root (после `root.bat`): session.sh открывает `brightness` на запись.

## Важно

- Root **рантаймовый**: разделы не пишутся, загрузчик и verified boot не трогаются. После перезагрузки шлема root исчезнет.
- **Одна попытка на загрузку**: если эксплойт не сработал — перезагрузите шлем и запустите снова.
- Эксплойт может занять до 15 минут.

## Отказ от ответственности

Только для личного устройства. Используете на свой страх и риск.

## Credits

Эксплойт и payload — KukiMisu (BUFFTER), компоненты RootBeer/RASPSU. Репозиторий — автоматизация запуска через adb.
