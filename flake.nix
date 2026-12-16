{
  description = "Nix flake for MoltenGram Desktop";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f (import nixpkgs {
        inherit system;
        config.problems.handlers.sphinx.unsupportedPython = "warn";
      }));

      mkMoltenGram =
        pkgs:
        let
          lib = pkgs.lib;

          pythonEnv = pkgs.python314.withPackages (
            ps:
            with ps;
            [
              requests
              beautifulsoup4
              lxml
              pillow
              pyyaml
              packaging
            ]
          );
          pyVer = pkgs.python314.pythonVersion;

          # MoltenGram pins an older tg_owt (WebRTC fork) than current nixpkgs:
          # its tgcalls submodule expects api/transport/field_trial_based_config.h
          # and rtc_base/third_party/sigslot/sigslot.h.
          tg_owt = pkgs.telegram-desktop.tg_owt.overrideAttrs (old: {
            version = "0-unstable-2026-10-30";
            src = pkgs.fetchFromGitHub {
              owner = "desktop-app";
              repo = "tg_owt";
              rev = "020feec5c040fdae2cf752c2c2be62ddde7c236d";
              fetchSubmodules = true;
              hash = "sha256-8flLg97e24E+YBBOBZfrb5+wv7dqY2QdENqvC3ShCIo=";
            };
          });

          tde2e = pkgs.tdlib.override { tde2eOnly = true; };
        in
        pkgs.stdenv.mkDerivation (finalAttrs: {
          pname = "moltengram-desktop";
          version = "7.4.4";

          src = pkgs.fetchFromGitHub {
            owner = "AltSquad";
            repo = "MoltenGram-Desktop";
            rev = "7324de9e32c3ec32e6fa344d2504507e26270e2e";
            fetchSubmodules = true;
            hash = "sha256-zW/2ZEZgNLYV4tMPuuhF+rMATR0j00PrK1tEKP/rmFA=";
          };

          nativeBuildInputs = [
            pkgs.pkg-config
            pkgs.cmake
            pkgs.ninja
            pkgs.python314
            pkgs.gobject-introspection
            pkgs.qt6.qtshadertools
            pkgs.qt6.wrapQtAppsHook
            pkgs.wrapGAppsHook3
          ];

          buildInputs = [
            pkgs.qt6.qtbase
            pkgs.qt6.qtsvg
            pkgs.qt6.qtwayland
            pkgs.qt6.qtimageformats
            pkgs.kdePackages.kcoreaddons
            pkgs.kdePackages.kwindowsystem
            pkgs.boost
            pkgs.ffmpeg
            pkgs.openal-soft
            pkgs.minizip-ng-compat
            pkgs.range-v3
            pkgs.tl-expected
            pkgs.rnnoise
            pkgs.microsoft-gsl
            pkgs.libfido2
            pkgs.ada
            tde2e
            pkgs.tlottie
            pkgs.wallet-engine
            tg_owt
            pkgs.protobuf
            pkgs.hunspell
            pkgs.pango
            pkgs.libpulseaudio
            pkgs.libvpx
            pkgs.openh264
            pkgs.opus
            pkgs.libjpeg_turbo
            pkgs.openssl
            pkgs.zlib
            pkgs.lz4
            pkgs.xxhash
            pkgs.libGL
            pkgs.libgbm
            pkgs.libdrm
            pkgs.libx11
            pkgs.libxtst
            pkgs.libxcomposite
            pkgs.libxdamage
            pkgs.libxrandr
            pkgs.libxext
            pkgs.libxrender
            pkgs.libxi
            pkgs.libxcb
            pkgs.wayland
            pkgs.libxkbcommon
            pkgs.gtk3
            pkgs.glib
            pkgs.glibmm_2_68
            pkgs.systemd
            pkgs.abseil-cpp
            pkgs.pipewire
            pkgs.dav1d
            pkgs.libepoxy
            pkgs.libwebp
            pkgs.libpng
            pkgs.sysprof
          ];

          cmakeFlags = [
            "-DTDESKTOP_API_ID=611335"
            "-DTDESKTOP_API_HASH=d524b414d21f4d37f08684c1df41ac9c"
            "-DDESKTOP_APP_DISABLE_AUTOUPDATE=ON"
            "-DDESKTOP_APP_DISABLE_CRASH_REPORTS=ON"
            "-DDESKTOP_APP_ENABLE_LTO=OFF"
          ];

          dontWrapQtApps = true;
          dontWrapGApps = true;

          preFixup = ''
            qtWrapperArgs+=("''${gappsWrapperArgs[@]}")
            qtWrapperArgs+=(--prefix LD_LIBRARY_PATH : "${
              lib.makeLibraryPath [
                pkgs.geoclue2
                pkgs.enchant_2
                pkgs.libpulseaudio
                pkgs.webkitgtk_4_1
                pkgs.pipewire
              ]
            }")
          '';

          installPhase = ''
            runHook preInstall

            mkdir -p $out/bin $out/lib/moltengram-desktop
            mkdir -p $out/share/applications
            mkdir -p $out/share/icons/hicolor/256x256/apps
            mkdir -p $out/share/licenses/moltengram-desktop

            srcRoot="$(cd .. && pwd)"
            if [ -x bin/Telegram ]; then
              cp bin/Telegram $out/lib/moltengram-desktop/MoltenGram-Desktop-bin
            else
              cp "$srcRoot/build/bin/Telegram" $out/lib/moltengram-desktop/MoltenGram-Desktop-bin
            fi
            chmod +x $out/lib/moltengram-desktop/MoltenGram-Desktop-bin

            mkdir -p $out/lib/moltengram-desktop/python
            cp -r "$srcRoot/Telegram/SourceFiles/extera/python" $out/lib/moltengram-desktop/python/extera
            cp -r "$srcRoot/Telegram/SourceFiles/extera/tgws" $out/lib/moltengram-desktop/python/tgws
            find $out/lib/moltengram-desktop/python -name __pycache__ -type d -prune -exec rm -rf {} +
            find $out/lib/moltengram-desktop/python -name '*.pyc' -type f -delete

            # Embedded CPython layout expected by extera_plugins.cpp:
            # <exe dir>/python311/lib/python${pyVer}/...
            pythonHome=$out/lib/moltengram-desktop/python311
            mkdir -p "$pythonHome/lib/python${pyVer}"
            for f in ${pkgs.python314}/lib/python${pyVer}/*; do
              name="$(basename "$f")"
              if [ "$name" = "site-packages" ]; then
                continue
              fi
              ln -s "$f" "$pythonHome/lib/python${pyVer}/$name"
            done
            ln -s ${pythonEnv}/lib/python${pyVer}/site-packages "$pythonHome/lib/python${pyVer}/site-packages"

            cat > $out/bin/moltengram-desktop <<WRAPPER
            #!${pkgs.stdenv.shell}
            export PYTHONNOUSERSITE=1
            exec $out/lib/moltengram-desktop/MoltenGram-Desktop-bin "\$@"
            WRAPPER
            chmod +x $out/bin/moltengram-desktop

            cat > $out/share/applications/moltengram-desktop.desktop <<DESKTOP
            [Desktop Entry]
            Type=Application
            Name=MoltenGram Desktop
            Comment=MoltenGram Desktop messaging client
            TryExec=moltengram-desktop
            Exec=moltengram-desktop -- %u
            Icon=moltengram-desktop
            Terminal=false
            Categories=Network;InstantMessaging;Chat;Qt;
            MimeType=x-scheme-handler/tg;x-scheme-handler/tonsite;x-scheme-handler/ton;application/x-moltengram-plugin;
            StartupWMClass=TelegramDesktop
            SingleMainWindow=true
            DESKTOP

            install -Dm644 "$srcRoot/Telegram/Resources/art/icon256.png" $out/share/icons/hicolor/256x256/apps/moltengram-desktop.png
            install -Dm644 "$srcRoot/LICENSE" $out/share/licenses/moltengram-desktop/LICENSE

            runHook postInstall
          '';

          postFixup = ''
            wrapQtApp "$out/bin/moltengram-desktop"
          '';

          meta = {
            description = "Cross-platform Telegram client with Material Expressive design and extended customization";
            homepage = "https://github.com/AltSquad/MoltenGram-Desktop";
            license = lib.licenses.gpl3Only;
            platforms = lib.platforms.linux;
            mainProgram = "moltengram-desktop";
          };
        });
    in
    {
      packages = forAllSystems (pkgs: {
        default = mkMoltenGram pkgs;
        moltengram-desktop = mkMoltenGram pkgs;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${mkMoltenGram pkgs}/bin/moltengram-desktop";
        };
      });
    };
}
