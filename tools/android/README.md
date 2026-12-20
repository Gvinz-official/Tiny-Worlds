# Сборка для Android

Результат — подписанный `build/android/TinyWorlds.apk` (Android 7.0+, arm64 и
32-битный ARM). Его можно выложить на itch.io или поставить на телефон напрямую.

## Один раз: настройка

1. **Шаблоны экспорта Godot 4.8** (как для Linux/Windows): в редакторе
   Editor → Manage Export Templates → Download.
2. **JDK 17 или новее** (Fedora):
   ```bash
   sudo dnf install java-21-openjdk-devel
   ```
3. **Android SDK.** Проще всего поставить Android Studio, или только
   command-line tools и в них:
   ```bash
   sdkmanager "platform-tools" "build-tools;36.1.0" "platforms;android-36" "cmdline-tools;latest"
   ```
4. В Godot: Editor → Editor Settings → Export → Android: укажите
   **Android SDK Path** и **Java SDK Path**.
5. **Ключ подписи** (если его ещё нет — первый раз):
   ```bash
   keytool -genkeypair -keystore tinyworlds-release.keystore -alias tinyworlds -keyalg RSA -keysize 2048 -validity 10000
   ```
   Пароль запишите в отдельный файл (одна строка). Ключ и пароль храните
   в надёжном месте и **не кладите в репозиторий**: все будущие версии
   нужно подписывать этим же ключом.

## Сборка

```bash
tools/android/export_apk.sh путь/к/tinyworlds-release.keystore путь/к/password.txt
```

Перед новой версией поднимите `version/code` (целое, +1) и `version/name`
в пресете Android в `export_presets.cfg`.

## Установка на телефон

Скопируйте APK на телефон и откройте его; Android попросит разрешить
установку из этого источника. Или через USB:
```bash
adb install -r build/android/TinyWorlds.apk
```

## Иконки

`python3 tools/android/make_icons.py` — пересобрать иконки из эмблемы игры.
