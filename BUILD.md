# Сборка — Karoto

Приложение собирается Flutter-тулчейном. Ниже — что нужно и как собрать APK.

## Требования

- Flutter 3.47.9 (stable), Dart 3.13
- JDK 17
- Android SDK: platform 35/36, build-tools 35/36
- Gradle — через wrapper, отдельно ставить не нужно

## Пути тулчейна на текущей сборочной машине

| Инструмент | Путь |
| --- | --- |
| Flutter 3.47.9 | `~/tools/flutter` |
| JDK 17 (Temurin) | `~/tools/jdk` |
| Android SDK | `~/android-sdk` |
| Gradle | wrapper, кэш в `~/.gradle` |

`flutter` на этой машине требует записываемый XDG-каталог, поэтому:

```bash
export XDG_CONFIG_HOME=$HOME/fluttersdk-config
```

## Сборка

```bash
./scripts/build-apk.sh
```

Скрипт сам выставляет `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT` и `XDG_CONFIG_HOME`,
затем запускает `flutter pub get` и `flutter build apk --release`.

Результат: `build/app/outputs/flutter-apk/app-release.apk`.

## Варианты APK

```bash
./scripts/build-apk.sh --split-per-abi
```

- `app-arm64-v8a-release.apk` (~20 МБ) — большинство современных телефонов, нужен именно этот
- `app-armeabi-v7a-release.apk` (~18 МБ) — старые 32-битные устройства
- `app-x86_64-release.apk` (~21 МБ) — эмуляторы

Универсальный APK весит больше, потому что включает все три ABI.

## Подпись

Релизные сборки подписываются ключом `android/keystore/karoto-release.jks`
(alias `karoto`, RSA 4096, срок 10000 дней). Пароли — в `android/key.properties`.

Оба файла в `.gitignore` и **не** попадают в репозиторий: сделайте резервную копию
отдельно. Потеря ключа означает, что обновить приложение в RuStore будет невозможно.

Включены все три схемы подписи (v1 JAR, v2, v3). Без v1 часть установщиков
и файловых менеджеров отказывается ставить APK с ошибкой
«Не удалось обработать пакет».

В CI ключ приходит из секретов репозитория — см. `RELEASE.md`.

## Проверки перед пушем

```bash
dart analyze --fatal-infos --fatal-warnings
flutter test
```

Ровно это же выполняет CI на каждый пуш в `main`.
