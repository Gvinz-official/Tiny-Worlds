# Страница на itch.io — всё для загрузки

Пакет для страницы игры на itch.io. Тексты описания: `page_ru.md` и `page_en.md`.

## Файлы

| Файл | Размер | Куда на itch.io |
|---|---|---|
| `cover.png` | 630×500 | **Cover image** (обложка в каталоге и поиске) |
| `cover_ru.png` | 630×500 | запасная обложка с русским подзаголовком |
| `banner.png` | 960×240 | **Edit theme → Banner** (шапка страницы) |
| `background.png` | 1920×1080 | **Edit theme → Background** (фон страницы) |
| `logo.png`, `logo_small.png` | прозрачный | логотип: в описание, соцсети, пресс-кит |
| `logo_ru.png`, `logo_ru_small.png` | прозрачный | то же с «Маленький остров» |
| `icon.png` | 256×256 | иконка игры (если понадобится) |
| `screenshots/01…07_*.png` | 1920×1080 | **Screenshots**, в этом порядке |
| `../gifs/*.gif` | 640×360 | гифки: можно вставить прямо в описание |

Сборки — архивы `TinyWorlds-<версия>-linux.zip` и `TinyWorlds-<версия>-windows.zip` (см. «Сборка» в корневом README).

## Как создать страницу

1. itch.io → **Dashboard → Create new project**.
2. **Title:** `Tiny Worlds: Little Island`. **Project URL:** например `tiny-worlds`.
3. **Short description:** строка «Short description» из `page_en.md`.
4. **Classification:** *Games*. **Kind of project:** *Downloadable*.
5. **Release status:** *In development* (пока версия rc) или *Released*.
6. **Pricing:** на ваш выбор — *No payments*, *Donate* (бесплатно с кнопкой доната) или *Paid* (можно с галочкой «Allow people to pay more»).
7. **Uploads:** загрузите оба zip и отметьте платформу у каждого: Linux-архиву — значок **Linux**, Windows-архиву — **Windows**. APK для телефонов (`TinyWorlds.apk`) — значок **Android**.
8. **Description:** вставьте раздел «Description» из `page_en.md` (можно добавить русский текст ниже, через разделитель). Между абзацами удобно вставить гифки.
9. **Genre:** *Simulation*.
10. **Tags** (до 10): `cozy`, `pixel-art`, `sandbox`, `relaxing`, `building`, `cute`, `animals`, `idle`, `singleplayer`, `godot`.
11. **AI generation disclosure:** itch.io просит честно указать, есть ли в игре контент, созданный ИИ. Музыка и звуки сгенерированы в ElevenLabs, графика нарисована кодом, который писал ИИ, тексты и переводы тоже писал ИИ. Поэтому ответ — **Yes**, отметьте графику, звук и текст.
12. **App store links / Community:** по желанию. Ссылку на донат (DonationAlerts) можно добавить в описание.
13. **Cover image** и **Screenshots** — файлы из таблицы выше.
14. **Visibility:** сначала *Draft*, посмотрите страницу, потом *Public*.
15. **Edit theme** (кнопка на странице игры): баннер, фон, цвета. Под палитру игры подходят: фон `#5FAFCF`, текст `#283B42`, ссылки `#3E7A4A`, кнопки `#D9B875`.

## Загрузка через butler (по желанию)

butler — консольная утилита itch.io: заливает только изменения и сам отмечает платформы.

```bash
butler login
butler push TinyWorlds-1.3.0-rc1-linux.zip <ваш-ник>/tiny-worlds:linux --userversion 1.3.0-rc1
butler push TinyWorlds-1.3.0-rc1-windows.zip <ваш-ник>/tiny-worlds:windows --userversion 1.3.0-rc1
butler push TinyWorlds.apk <ваш-ник>/tiny-worlds:android --userversion 1.3.0-rc1
```

## Пересобрать арт

Нужен дисплей или Xvfb. Raw-рендеры кладутся в любую временную папку.

```bash
ITCH_RAW=/tmp/itch_raw godot --path . --resolution 1920x1080 -s tools/marketing/render_itch.gd
TRAILER_STILLS=/tmp/itch_raw godot --path . --resolution 1920x1080 --fixed-fps 30 -s tools/marketing/record_trailer.gd
python3 tools/marketing/make_itch.py /tmp/itch_raw marketing/itch
```
