# MoltenGram Desktop — Nix / NixOS flake

Неофициальный Nix-флейк для сборки [MoltenGram-Desktop](https://github.com/AltSquad/MoltenGram-Desktop) (Telegram-клиент на базе exDesktop / Telegram Desktop) из исходников.

Флейк собирает приложение из исходного кода с сабмодулями (включая WebRTC/tg_owt, Rust-библиотеки `tlottie`/`wallet-engine`, `tde2e` и т. д.) и устанавливает:

- `bin/moltengram-desktop` — launcher;
- `lib/moltengram-desktop/` — бинарник, Python-плагины `extera`/`tgws` и встроенный рантайм Python 3.14 с зависимостями (`requests`, `bs4`, `lxml`, `pillow`, `PyYAML`, `packaging`);
- `.desktop`-файл, иконку и лицензию.

## Требования

- NixOS или другая система с Nix и включёнными flakes (`experimental-features = nix-command flakes`);
- архитектура `x86_64-linux`;
- ~10 ГБ свободного места под сборку и ~8 ГБ ОЗУ (лучше 16 ГБ).

## Быстрый запуск без установки

```bash
nix run github:nyapiu/MoltenGram-Desktop-flake
```

## Сборка

```bash
nix build github:nyapiu/MoltenGram-Desktop-flake
./result/bin/moltengram-desktop
```

Или из локальной копии репозитория:

```bash
git clone https://github.com/nyapiu/MoltenGram-Desktop-flake.git
cd MoltenGram-Desktop-flake
nix build .#
./result/bin/moltengram-desktop
```

## Готовые бинарники (бинарный кеш Cachix)

Сам флейк собирает пакет из исходников, но один и тот же атрибут может ставиться и как готовая сборка — без компиляции у себя. Для этого сборка заливается в бинарный кеш Nix (Cachix) через GitHub Actions:

- workflow `.github/workflows/nix-build.yml` запускается при изменениях `flake.nix` и `flake.lock` и вручную (`Actions` → `Nix build` → `Run workflow`);
- если в настройках репозитория заданы переменная `CACHIX_CACHE` (имя кеша на cachix.org, по умолчанию `moltengram-desktop`) и секрет `CACHIX_AUTH_TOKEN`, собранные пути автоматически пушатся в Cachix;
- без секрета workflow всё равно собирает пакет и загружает артефакт `moltengram-desktop-x86_64-linux` (tar с `result/`).

Чтобы Nix брал готовый бинарь из кеша вместо локальной сборки, добавьте субститутер в конфигурацию NixOS (публичный ключ кеша возьмите на `https://<имя-кеша>.cachix.org/nix-cache-info`):

```nix
{
  nix.settings = {
    extra-substituters = [ "https://moltengram-desktop.cachix.org" ];
    extra-trusted-public-keys = [ "moltengram-desktop.cachix.org-1:ПУБЛИЧНЫЙ_КЛЮЧ" ];
  };

  environment.systemPackages = [
    (builtins.getFlake "github:nyapiu/MoltenGram-Desktop-flake").packages.x86_64-linux.default
  ];
}
```

Либо временно, без правки `configuration.nix`:

```bash
nix profile install --extra-substituters https://moltengram-desktop.cachix.org \
  --extra-trusted-public-keys "moltengram-desktop.cachix.org-1:ПУБЛИЧНЫЙ_КЛЮЧ" \
  github:nyapiu/MoltenGram-Desktop-flake
```

Если кеш не настроен, `packages.x86_64-linux.default` просто соберётся из исходников — синтаксис установки тот же, выбор «бинарник или сборка» определяется наличием пакета в кеше/субститутере.

### Настройка кеша (для владельца репозитория)

1. Создайте кеш на [cachix.org](https://cachix.org) (например, `moltengram-desktop`; другое имя задайте переменной репозитория `CACHIX_CACHE`).
2. В `Settings → Secrets and variables → Actions` добавьте секрет `CACHIX_AUTH_TOKEN` (токен из Cachix → Account settings → Auth tokens).
3. Запустите workflow `Nix build` вручную или пушем в `main` — после сборки пакет появится в кеше, и следующие установки будут без компиляции.

## Установка в профиль пользователя

```bash
nix profile install github:nyapiu/MoltenGram-Desktop-flake
```

После установки приложение появится в меню как **MoltenGram Desktop**, запуск из терминала:

```bash
moltengram-desktop
```

Удалить:

```bash
nix profile remove moltengram-desktop
```

## Установка в NixOS (flake-конфигурация)

Добавьте флейк в `inputs` вашего `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    moltengram.url = "github:nyapiu/MoltenGram-Desktop-flake";
  };

  outputs = { self, nixpkgs, moltengram, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        {
          environment.systemPackages = [
            moltengram.packages.x86_64-linux.default
          ];
        }
      ];
    };
  };
}
```

Затем `sudo nixos-rebuild switch --flake .#myhost` (и `nix flake update` для обновления).

Либо без добавления input, прямо в `configuration.nix`:

```nix
environment.systemPackages = [
  (builtins.getFlake "github:nyapiu/MoltenGram-Desktop-flake").packages.x86_64-linux.default
];
```

## Home Manager

```nix
{ inputs, ... }:
{
  home.packages = [
    inputs.moltengram.packages.x86_64-linux.default
  ];
}
```

## Wayland / X11

Приложение использует штатный Qt-плагин платформы (`wayland` или `xcb`). Принудительно выбрать платформу можно так:

```bash
QT_QPA_PLATFORM=wayland moltengram-desktop
QT_QPA_PLATFORM=xcb moltengram-desktop
```

Для системы на Wayland (Hyprland, Sway, KDE) убедитесь, что в сессии заданы `XDG_SESSION_TYPE=wayland` и `WAYLAND_DISPLAY` — их выставляет Wayland-композитор/display manager.

## Telegram API credentials

По умолчанию сборка использует публичные API-ключи официального Telegram Desktop (`TDESKTOP_API_ID=611335`, `TDESKTOP_API_HASH=d524b414d21f4d37f08684c1df41ac9c`). Если вы хотите собрать клиент со своими ключами с [my.telegram.org](https://my.telegram.org):

1. Отредактируйте `flake.nix` в локальной копии репозитория:

```nix
  cmakeFlags = [
    "-DTDESKTOP_API_ID=ВАШ_API_ID"
    "-DTDESKTOP_API_HASH=ВАШ_API_HASH"
    ...
  ];
```

2. Соберите: `nix build .#`.

## Обновление исходников MoltenGram

Исходники зафиксированы в `flake.nix` (`src = fetchFromGitHub { ... }`). Чтобы обновить до нового коммита:

```bash
# 1. Получить новую ревизию
git ls-remote https://github.com/AltSquad/MoltenGram-Desktop.git HEAD

# 2. Вписать новый rev в flake.nix, временно оставить старый hash
# 3. Собрать — Nix сообщит правильный hash:
nix build .#
#    ... got: sha256-XXXX ...
# 4. Заменить hash на полученный и пересобрать
nix build .#
```

## Структура

- `flake.nix` — входная точка флейка, описание пакета (`mkMoltenGram`), `packages` и `apps`;
- `.github/workflows/nix-build.yml` — сборка в GitHub Actions и пуш в бинарный кеш Cachix;
- `README-FLAKE.md` — эта инструкция.

## Что делает derivation

- Собирает проект CMake/Ninja с `DESKTOP_APP_USE_PACKAGED=ON` (системные библиотеки из nixpkgs вместо проприетарных `Libraries/` из upstream-сборки).
- Использует закреплённый `tg_owt` от 2026-10-30 — именно его API ожидает сабмодуль `tgcalls` в этой версии MoltenGram (свежий `tg_owt` из nixpkgs несовместим по заголовкам).
- Отключает автообновление и crash reports (`DESKTOP_APP_DISABLE_AUTOUPDATE`, `DESKTOP_APP_DISABLE_CRASH_REPORTS`), LTO выключен для ускорения сборки.
- Кладёт рядом с бинарником `python/extera`, `python/tgws` и каталог `python311` (историческое имя, которое ожидает встроенный загрузчик плагинов в `Telegram/SourceFiles/extera/extera_plugins.cpp`; внутри — рантайм Python 3.14).
- Оборачивает launcher через `wrapQtApp`/`wrapGAppsHook3`, добавляя Qt-плагины и `LD_LIBRARY_PATH` для `libpulseaudio`, `webkitgtk`, `enchant`, `geoclue`, `pipewire`.

## Известные ограничения

- Флейк рассчитан только на `x86_64-linux`.
- Сборка из исходников занимает заметное время (десятки минут на 8–16 ядрах).
- Официальные бинарные релизы MoltenGram не используются — всё собирается из исходников.
