# Откат — отменить каждое изменение

Всё, что делает эта настройка, обратимо. Команды `adb` выполняйте с компьютера
с подключённым телефоном (отладка по USB включена).

## Приложения

Каждое приложение — обычная установка; удаление `adb uninstall <пакет>`:

| Приложение | Пакет |
|---|---|
| Termux | `com.termux` |
| Termux:Widget | `com.termux.widget` |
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

IR Blaster (`org.nslabs.ir_blaster`), J2ME Loader (`ru.playsoftware.j2meloader`)
и Magisk могли стоять до этого — удаляйте, только если ставили сами.

## Пакеты Termux и меню `qt`

- Поставлены: `openssh dnsutils jq traceroute zip unzip nmap dialog`. Убрать в Termux:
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

## Модуль USB-флешки (необязательный, Magisk)

Если ставили модуль USB tools:

- Заменить/откатить: `magisk --install-module <ваш-модуль>.zip`, перезагрузка.
- Удалить совсем:
  `adb shell su -c 'touch /data/adb/modules/<модуль>/remove'`, перезагрузка, затем
  `adb shell su -c 'rm -rf /data/adb/usbtools /data/adb/usbmode.parked'`.

## ИК-пульты и макросы

Пульты и макросы хранятся в данных приложения IR Blaster. Удалите пульт
(«Ещё → Удалить») или макрос («Макросы → Действия → удалить») в приложении либо
удалите IR Blaster. Источники ИК-кодов — в [IR.md](IR.md).

## Профили J2ME

- Профиль по умолчанию `QinQVGA` был настроен. Чтобы вернуть профиль, положите
  обратно свой сохранённый `config.json` в
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/templates/<Профиль>/`.
- Добавленные профили `Qin128x160`, `Qin176x220`, `Qin320x240` — удалите папки:
  `adb shell rm -r /sdcard/Android/data/ru.playsoftware.j2meloader/files/templates/Qin128x160`
  (и так же два других).

## Режим Neoclassic и копии сохранений

- `qin.sh games --neo` — `scripts/qin.sh games --classic --apply` убирает фильтр
  у всех игр. Настройки, которые заменил каждый запуск, лежат в
  `backup/<дата>-games/`. Сами файлы: удалите `qin*` из `shaders/` в
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/`.
- `qin.sh saves install` — остановить скрипт и удалить его:
  `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm -r /data/adb/service.d/j2me-save?.sh /data/adb/j2me-save?'"`.
  Копии останутся в `Documents/j2me-saves`; удалите их сами, если не нужны.

## Стартовый экран

`scripts/qin.sh start remove`, до удаления меню игр. Вручную:

- `adb shell "su -c 'rm /data/adb/service.d/qin-start-boot.sh'"`: Termux больше не
  открывается после перезагрузки.
- В Termux: `rm $PREFIX/bin/qin-start ~/.hushlogin` (второе возвращает приветствие
  Termux; оставьте, если файл был ваш) и удалите из `~/.bashrc` строку, которая
  кончается на `# qin-start`.

## Меню игр на телефоне

- В Termux: `rm $PREFIX/bin/games $PREFIX/bin/qin-root.sh ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- С компьютера: `adb shell "su -c 'rm -r /data/adb/j2me-menu'"`. Вместе с этим
  удалятся и настройки, которые меню заменило (`state/previous`): если они нужны,
  сначала скопируйте их.
- В `~/.termux/termux.properties` удалите строки
  `hide-soft-keyboard-on-startup = true` и
  `disable-terminal-session-change-toast = true`, если не задавали их сами.
- Уберите значок с главного экрана, если делали его, а в Magisk → Superuser выключите Termux.
- Если `qin.sh games` прервали на середине, может остаться `/data/adb/j2me-set.run*`:
  там настройки, которые заменил тот запуск.

## Настройки, которые меняли на сессию

- **Private DNS** ставили на `hostname` / `dns.adguard-dns.com`. Выключить:
  `adb shell settings put global private_dns_mode off && adb shell settings delete global private_dns_specifier`.
- **`stay_on_while_plugged_in`** вернули в `0`.
- **Отладку по USB** выключите сами: Настройки → Для разработчиков → Отладка по USB.
