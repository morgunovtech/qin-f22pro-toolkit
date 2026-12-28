# Откат — отменить каждое изменение

Всё, что делает эта настройка, обратимо. Команды `adb` выполняйте с компьютера
с подключённым телефоном (отладка по USB включена).

## Одной командой

`./uninstall.sh` убирает [игры](#игры), затем `qt`, `qin-remote`, `qin-usb`, `qin-router`, приложение «Mac», стартовый экран и его скрипт из `/data/adb` и возвращает
настройки Termux, поворот экрана и Private DNS, какими они были до первой установки.
С `--tools` игры остаются, и стартовый экран с ними, если их ставили вместе с ним. Остальные приложения и
пакеты Termux остаются; команда назовёт те, что поставил установщик.

Если стартовый экран ставила версия 1.5.0 или старше, прежние настройки Termux
нигде не записаны: команда уберёт две строки, которые та добавила.

## Приложения

Каждое приложение — обычная установка; удаление `adb uninstall <пакет>`:

| Приложение | Пакет |
|---|---|
| Termux | `com.termux` |
| WiFiAnalyzer | `com.vrem.wifianalyzer` |
| Binary Eye | `de.markusfisch.android.binaryeye` |
| Markor | `net.gsantner.markor` |
| Syncthing-Fork | `com.github.catfriend1.syncthingfork` |
| Simple USB Terminal | `de.kai_morich.simple_usb_terminal` |
| GPSTest | `com.android.gpstest` |
| AndrOBD | `com.fr3ts0n.ecu.gui.androbd` |
| PCAPdroid | `com.emanuelef.remote_capture` |
| AirGuard | `de.seemoo.at_tracking_detection` |
| BLE Radar | `f.cking.software` |
| J2ME Loader: **вместе с ним удалятся ваши игры и сохранения** | `ru.playsoftware.j2meloader` |

IR Blaster (`org.nslabs.ir_blaster`) и Magisk могли стоять до этого — удаляйте, только если ставили сами.

## Пакеты Termux и меню `qt`

- Поставлены: `openssh dnsutils jq traceroute zip unzip nmap`, а для игр ещё `dialog`. Убрать в Termux:
  `pkg uninstall openssh dnsutils jq traceroute zip unzip nmap dialog`.
- `qt` лежит в `$PREFIX/bin/qt`. Убрать: `rm $PREFIX/bin/qt` и строку `qt — …`
  (и `export QT_LANG=…`, если добавляли) из `~/.bashrc`.
- `sshd` этой настройкой не запускается и не включается.

## Раскладка главного экрана

Инструменты сдвинуты в первые два ряда лаунчера 4×4. Чтобы вернуть свою
раскладку, примените заранее сохранённую базу лаунчера:

```sh
# своя сохранённая база, скопированная в config/launcher_4_by_4.db
# (scripts/qin.sh backup сохраняет её как backup/<дата>/launcher_4_by_4.db)
scripts/qin.sh restore-launcher --apply
```

Скрипт останавливает лаунчер, кладёт файл, возвращает владельца и SELinux-метку.
(База лаунчера уникальна для устройства/владельца и **не** входит в репозиторий —
сохраните свою до смены раскладки.)

## Флешка

`uninstall.sh` убирает с телефона строку и её скрипт, а диск оставляет, потому что на нём ваши
файлы: до перезагрузки телефона они в папке `USB`. Скопируйте нужное.

**Папка `USB` пуста или `uninstall.sh` сказал, что файлы только на диске?** Пока не удаляйте его: запустите
`install.sh` ещё раз, выберите «Флешка» и скопируйте файлы на компьютере.

Только когда файлы у вас, удалите диск:

```sh
adb shell su -c 'rm -r /data/adb/qin-usb'
```

Место освободится после перезагрузки телефона. Диск другого размера: скопируйте с него файлы, удалите
его командой выше, перезагрузите телефон и снова выберите «Флешка».

Обычный USB (файлы, adb) не вернулся: перезагрузите телефон. Перезагрузку этот режим не
переживает.

## Wi-Fi роутер

`uninstall.sh` выключает его и убирает. После выключения ничего не остаётся: режим полёта, мобильный интернет
и правила сети такие, как были, а имя и пароль в настройках Android он не менял. Вручную:

```sh
adb shell "su -c 'sh /data/adb/service.d/qin-router.sh off; rm -r /data/adb/service.d/qin-router.sh /data/adb/qin-router'"
```

Если на нём стоит Tailscale (`qin.sh home`), обе команды убирают с телефона и его вместе с ключом. На сайте Tailscale машина `qin`
остаётся в списке: удалите её там. Чтобы оставить роутер, но не ходить через дом, выберите на его экране «Раздавать без дома».

## Долгое нажатие цифр

`uninstall.sh` убирает его сам. Вручную:

```sh
adb shell "su -c 'rm -f /data/adb/service.d/qin-keys.sh /data/adb/qin-start/keys; reboot'"
```

## ИК-пульты и макросы

Пульты и макросы хранятся в данных приложения IR Blaster. Удалите пульт
(«Ещё → Удалить») или макрос («Макросы → Действия → удалить») в приложении либо
удалите IR Blaster. Источники ИК-кодов — в [IR.md](IR.md).

## Стартовый экран вручную

- `adb shell "su -c 'cd /data/adb && rm -rf qin-start/state/open && sh qin-start/qin-screen.sh as-was && rm -r service.d/qin-start-boot.sh qin-start'"`:
  экран поворачивается как раньше, и Termux больше не открывается после перезагрузки. Сначала закройте Termux.
- В Termux: `rm -f $PREFIX/bin/qin-start $PREFIX/bin/qin-remote $PREFIX/bin/qin-usb $PREFIX/bin/qin-router $PREFIX/bin/qin-root.sh ~/.hushlogin` (последнее
  возвращает приветствие Termux; оставьте, если файл был ваш) и удалите из `~/.bashrc`
  строку, которая кончается на `# qin-start`.
- В `~/.termux/termux.properties` удалите `hide-soft-keyboard-on-startup = true`,
  `disable-terminal-session-change-toast = true`, `back-key = escape` и `extra-keys = []`, если не
  задавали их сами. Прежние строки лежат в файлах `termux.properties`, `back-key` и
  `extra-keys` в `~/.config/qin-f22pro`: верните их на место.
- Размер букв: двумя пальцами на терминале.
- В Magisk → Superuser выключите Termux.

## Игры

`./uninstall.sh --games` убирает только игры и оставляет инструменты; без этого слова команда сначала делает то же самое:

1. кладёт нынешние настройки игр и те, что были до них, в
   `Documents/j2me-settings-<дата>.tar.gz`;
2. возвращает каждой игре настройки, которые были до первого изменения, без наших
   фильтров. Игра, которую впервые настроило меню, остаётся со своими настройками;
3. убирает фильтры `shaders/qin*` и четыре профиля, если вы их не меняли;
4. останавливает и убирает копирование сохранений. Готовые копии остаются в
   `Documents/j2me-saves`;
5. останавливает игровой режим, возвращает настройки, которые он менял, и снова включает
   отчёты эмулятора;
6. убирает меню, а также стартовый экран с его настройками Termux и поворота, если им
   не пользуются инструменты.

Без root команда убирает только профили. С root ей нужен `jq` в Termux, поэтому не удаляйте Termux раньше. J2ME Loader, игры и
сохранения остаются. **Вместе с J2ME Loader удалятся ваши игры и сохранения.** `scripts/games.sh backup`
копирует сохранения и настройки, но не игры: файлы `.jar` сберегите сами.

Вручную:

- `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm /data/adb/service.d/j2me-save?.sh; ls -d /data/adb/j2me-saves/kept-* /data/adb/j2me-saves/restore/old/*'"`:
  копии сохранений. Если команда назвала папки, в них сохранения из прерванного восстановления: сначала перенесите их.
  «No such file» значит, что таких нет. Потом `adb shell "su -c 'rm -r /data/adb/j2me-saves'"`.
- `adb shell "su -c 'sh /data/adb/service.d/j2me-mode.sh off && rm -r /data/adb/service.d/j2me-mode.sh /data/adb/j2me-mode'"`:
  игровой режим; сначала вернутся настройки.
- `adb shell "su -c 'sh /data/adb/j2me-menu/scripts/j2me-set.sh undo && rm -r /data/adb/j2me-menu'"`: шаги 1–3, отчёты
  эмулятора, а потом файлы самого меню. Если команда остановилась, ничего не удалено: сделайте, что она пишет, и повторите.
- В Termux: `rm $PREFIX/bin/games ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- В `/sdcard/Android/data/ru.playsoftware.j2meloader/files/` файлов `shaders/qin*` уже нет;
  оставшиеся `templates/Qin*` — те, что вы меняли.

## Настройки, которые меняли на сессию

- **Private DNS** с `--dns` ставится на `hostname` / `dns.adguard-dns.com`. Выключить:
  `adb shell settings put global private_dns_mode off && adb shell settings delete global private_dns_specifier`.
- **`stay_on_while_plugged_in`** вернули в `0`.
- **Отладку по USB** выключите сами: Настройки → Для разработчиков → Отладка по USB.
