# doopath.tg-ws-proxy

[![Лицензия: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Omarchy](https://img.shields.io/badge/Omarchy-4.x-1793d1)

**tg-ws-proxy в баре Omarchy.** Иконка-самолётик показывает состояние
user-юнита `tg-ws-proxy`, левый клик открывает панель, правый — запускает или
останавливает прокси, а кнопка **Open in Telegram** отдаёт ссылку
`tg://proxy?…` самому Telegram Desktop.

Плагин не ставит и не настраивает сам прокси: он управляет юнитом и собирает
ссылку из его же `ExecStart`.

## Возможности

- **Состояние в баре.** Акцентный цвет — работает, приглушённый — остановлен,
  красный — упал, серый — юнит не найден. В подсказке — uptime и расшифровка
  кнопок мыши.
- **Start / Stop / Restart** через `systemctl --user`. Root не нужен, sudoers
  не трогается.
- **Open in Telegram** — `xdg-open` со ссылкой `tg://proxy`, собранной из
  `--host`, `--port` и `--secret` юнита. Telegram Desktop забирает её сам.
- **Порт и secret в панели** — те же значения, что в юните, плюс состояние
  автозапуска (`UnitFileState`).
- **Секрета нет — нечего открывать.** Если в юните не окажется `--secret`,
  кнопка блокируется и панель объясняет почему, вместо битой ссылки.
- **Экономично.** Статус опрашивается не чаще раза в 2.5 с, панель одна.

| Вид иконки | Состояние | Значение |
| --- | --- | --- |
| акцентный цвет | `active` | прокси работает |
| приглушённый | `inactive` | остановлен |
| красный | `failed` | юнит завершился с ошибкой |
| серый | `missing` | юнита `tg-ws-proxy.service` нет |

## Требования

- **Omarchy 4.x** с шеллом `omarchy-shell` (Quickshell).
- Прокси [Flowseal/tg-ws-proxy](https://github.com/Flowseal/tg-ws-proxy) и
  user-юнит `tg-ws-proxy.service`, запускающий его с `--secret`
  (например `~/.local/share/tg-ws-proxy/venv/bin/python -m proxy.tg_ws_proxy
  --port 1443 --secret <hex>`).
- **Telegram Desktop**, зарегистрированный на `x-scheme-handler/tg`
  (у пакета `telegram-desktop` это по умолчанию).

## Установка

```bash
omarchy plugin add https://github.com/doopath/omarchy-tg-ws-proxy.git --enable --yes
```

Команда клонирует плагин в `~/.config/omarchy/plugins/doopath.tg-ws-proxy` и
включает его в правой секции бара. Если плагин уже добавлен, но выключен:

```bash
omarchy plugin enable doopath.tg-ws-proxy right
```

Для разработки (правки на месте) — симлинк вместо клона:

```bash
ln -sfn ~/Files/code/omarchy-tg-ws-proxy ~/.config/omarchy/plugins/doopath.tg-ws-proxy
omarchy-shell shell rescanPlugins
omarchy plugin enable doopath.tg-ws-proxy right
```

Юнит должен существовать до включения виджета — иначе иконка будет в состоянии
`missing`. Проверка:

```bash
systemctl --user status tg-ws-proxy
omarchy-shell doopath.tg-ws-proxy refresh
```

## Использование

### Мышь

| Действие | Результат |
| --- | --- |
| Левый клик | открыть / закрыть панель |
| Правый клик | Start, если юнит не `active`; Stop, если `active` |
| Средний клик | Restart |
| `Esc` или клик вне панели | закрыть панель |

### Панель

Состояние и uptime, порт, secret и состояние автозапуска. Кнопки:

- **Start / Stop / Restart** — управление user-юнитом;
- **Open in Telegram** — отдать ссылку `tg://proxy` в Telegram Desktop;
- **Logs** — `journalctl --user -u tg-ws-proxy -f -n 200` в плавающем
  терминале Omarchy.

Ошибка последнего действия остаётся в панели до следующего.

### IPC

```bash
omarchy-shell doopath.tg-ws-proxy toggle           # старт / стоп
omarchy-shell doopath.tg-ws-proxy openInTelegram   # открыть ссылку в Telegram
omarchy-shell doopath.tg-ws-proxy refresh          # обновить статус
omarchy-shell doopath.tg-ws-proxy open             # открыть панель (алиас: show)
omarchy-shell doopath.tg-ws-proxy close            # закрыть панель (алиас: hide)
```

### Горячая клавиша (необязательно)

```lua
o.bind("SUPER + SHIFT + T", "TG WS Proxy toggle", "omarchy-shell doopath.tg-ws-proxy toggle")
```

Затем `hyprctl reload && hyprctl configerrors`.

### Автозапуск

Плагин показывает `UnitFileState`, но не переключает его: включением прокси
при входе владеет systemd, а не виджет. Если Stop нажат вручную, прокси
поднимется при следующем входе — так задумано.

```bash
systemctl --user enable  tg-ws-proxy   # автозапуск при входе
systemctl --user disable tg-ws-proxy   # только вручную
```

## Диагностика

**Иконка серая, в панели «tg-ws-proxy не установлен».**

```bash
systemctl --user cat tg-ws-proxy | head -20
systemctl --user show tg-ws-proxy -p LoadState
```

Юнита нет или он называется иначе — плагин ищет `tg-ws-proxy.service`.

**«В юните нет --secret».**

Плагин разбирает `ExecStart` и ждёт явный `--secret <hex>`. Без него Telegram
не авторизует клиента (прокси сгенерирует случайный secret на каждый старт).
Добавьте `--secret` в юнит:

```bash
systemctl --user edit --full tg-ws-proxy   # … --secret $(openssl rand -hex 16)
```

**Open in Telegram ничего не открывает.**

```bash
xdg-mime query default x-scheme-handler/tg   # ожидается org.telegram.desktop.desktop
omarchy-shell doopath.tg-ws-proxy openInTelegram
```

Если Telegram запущен с `-startintray`, окно может остаться за другими
окнами — это поведение Telegram, а не плагина.

**Плагин не появился в баре.**

```bash
omarchy plugin list --json | grep doopath.tg-ws-proxy
omarchy-shell shell rescanPlugins
```

Симлинк из `~/Files/code` шелл помечает предупреждением «Module path is
outside of the config folder» — это нормально для разработки; после правок
делайте `omarchy-shell shell rescanPlugins`.

## Безопасность

- Код без сети, `eval` и подстановки пользовательских строк в shell: действия
  идут фиксированными argv (`systemctl --user start|stop|restart tg-ws-proxy`,
  `xdg-open <ссылка>`), в терминал уходит только команда с
  `Util.shellQuote`.
- В панели **показывается** secret (он и так лежит в юните и в `ps`), но
  никуда не передаётся.
- `textFormat: Text.PlainText` на всех текстах, чтобы вывод команд не
  разбирался как rich text.

## Разработка

```
manifest.json   # манифест плагина (schemaVersion 1)
BarWidget.qml   # иконка, опрос статуса, IPC, действия
Panel.qml       # панель управления
i18n/           # en.json, ru.json
```

```bash
omarchy plugin validate .
omarchy-shell shell rescanPlugins
journalctl --user -b | grep -i tg-ws-proxy
```

## Лицензия

MIT. См. [LICENSE](LICENSE).
