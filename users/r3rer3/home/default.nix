{username}: {
  inputs,
  lib,
  pkgs,
  pkgs-unstable,
  pkgs-mozilla,
  ...
}: let
  # GPU rasterization + VA-API video decode for Chromium-based browsers.
  # Hardware decode needs nvidia-vaapi-driver installed at the host level
  # (hosts/r3rer3-linux); native Wayland is already handled by NIXOS_OZONE_WL.
  chromiumPerfFlags = [
    "--ignore-gpu-blocklist"
    "--enable-gpu-rasterization"
    "--enable-zero-copy"
    "--enable-features=VaapiVideoDecodeLinuxGL,VaapiIgnoreDriverChecks"
  ];

  # nixpkgs-unstable (and master) still pin Devin Desktop 3.14.30819, whose
  # download upstream has deleted (404), so the build fails. Take the current
  # build from upstream's update feed instead, which gives url and sha256hash:
  #   curl -s https://windsurf-stable.codeium.com/api/update/linux-x64/stable/latest
  #   curl -s https://windsurf-stable.codeium.com/api/update/darwin-arm64/stable/latest
  # Both builds are still VS Code 1.141.2, so only the source changes. The
  # override stops applying once nixpkgs has caught up; remove it then.
  devin-desktop = let
    version = "3.14.30833";
    base = "https://windsurf-stable.codeiumdata.com";
    commit = "a165b2eb0a68542b92a3c89cc68b4700e819a409";
    srcs = {
      x86_64-linux = {
        url = "${base}/linux-x64/stable/${commit}/Devin-linux-x64-${version}.tar.gz";
        sha256 = "735f80f9a7851c043b7a19595a396a3f9352629aae388b1af5aa868064a93c6a";
      };
      aarch64-darwin = {
        url = "${base}/darwin-arm64/stable/${commit}/Devin-darwin-arm64-${version}.zip";
        sha256 = "d34cdfbda119aff9a81cc1be36344385a3f836f4c370b121ae554ec11dac9fe1";
      };
    };
  in
    pkgs-unstable.devin-desktop.overrideAttrs (old:
      lib.optionalAttrs (lib.versionOlder old.version version) {
        inherit version;
        src = pkgs.fetchurl srcs.${pkgs.stdenv.hostPlatform.system};
      });

  # Cursor was renamed Grok Build on 2026-11-30, but nixpkgs-unstable (and
  # master) still pin the Cursor-branded 3.27.22 as code-cursor. Take the
  # current build from upstream's update feed instead, which gives version,
  # commitSha and downloadUrl:
  #   curl -s https://api2.cursor.sh/updates/api/download/stable/linux-x64/cursor
  #   curl -s https://api2.cursor.sh/updates/api/download/stable/darwin-arm64/cursor
  # So far upstream only renamed the outside: the macOS bundle is now
  # "Grok Build.app" and both builds gained a `grok-build` command next to
  # `cursor`, while the Linux layout, the bundle id, ~/.cursor and the cursor://
  # scheme are unchanged. The override stops applying once nixpkgs has caught
  # up; remove it then.
  grok-build-desktop = let
    version = "3.33.23";
    base = "https://downloads.cursor.com/production/2e11a4762cfadb754c867325465bb36973a214ed";
    inherit (pkgs.stdenv.hostPlatform) isDarwin system;
    srcs = {
      x86_64-linux = {
        url = "${base}/linux/x64/Cursor-${version}-x86_64.AppImage";
        hash = "sha256-OUxFphI3ihFnW5zZQ0wxkWMbFzQhNcIPOaEMjmSuBDw=";
      };
      aarch64-darwin = {
        url = "${base}/darwin/arm64/GrokBuild-darwin-arm64.dmg";
        hash = "sha256-ANamx8suQahImpIgvNdYEspnMMEwA375PWvxruPGpSg=";
      };
    };
    src = pkgs.fetchurl srcs.${system};
    # 3.33 ships its own ripgrep build where nixpkgs expects @vscode/ripgrep
    ripgrep = "@cursor/ripgrep-${
      if isDarwin
      then "darwin-arm64"
      else "linux-x64"
    }/bin/rg";
    app = "$out/Applications/Grok Build.app";
  in
    pkgs-unstable.code-cursor.overrideAttrs (old:
      lib.optionalAttrs (lib.versionOlder old.version version) (
        {
          inherit version;
          postPatch = builtins.replaceStrings ["@vscode/ripgrep/bin/rg"] [ripgrep] old.postPatch;
        }
        // (
          if isDarwin
          then {
            inherit src;
            sourceRoot = "Grok Build.app";
            installPhase = builtins.replaceStrings ["Cursor.app"] ["Grok Build.app"] old.installPhase;
            postInstall =
              (old.postInstall or "")
              + ''
                ln -s "${app}/Contents/Resources/app/bin/grok-build" $out/bin/grok-build
              '';
          }
          else {
            src = pkgs-unstable.appimageTools.extract {
              inherit (old) pname;
              inherit version src;
            };
            sourceRoot = "${old.pname}-${version}-extracted/usr/share/cursor";
            postInstall =
              (old.postInstall or "")
              + ''
                ln -s $out/lib/cursor/bin/grok-build $out/bin/grok-build
              '';
            # nixpkgs generates the launcher entry; name it as upstream's now is
            preFixup =
              old.preFixup
              + ''
                sed -i 's/^Name=Cursor$/Name=Grok Build/' $out/share/applications/cursor.desktop
              '';
          }
        )
      ));
in {
  # You can import other home-manager modules here
  imports = [
    # If you want to use modules your own flake exports (from modules/home-manager):
    # outputs.homeManagerModules.example

    # Or modules exported from other flakes (such as nix-colors):
    # inputs.nix-colors.homeManagerModules.default

    # You can also split up your configuration and import pieces of it here:
    ./alacritty
    ./git
    ./hermes
    ./newsboat.nix
    ./nvim
    ./shell
    ./ssh
  ];

  home = {
    inherit username;
    homeDirectory = "${
      if pkgs.stdenv.isDarwin
      then "/Users"
      else "/home"
    }/${username}";
  };

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs;
    [
      # nix editor tooling
      nil
      alejandra
      nixd

      # communication
      weechat
      rainbowstream
      redlib

      # organization
      pkgs-unstable.obsidian

      # music
      pkgs-unstable.spotify

      # email
      thunderbird-latest-unwrapped

      # fonts
      freetype

      # programming languages
      luajit
      luajitPackages.fennel

      # latex to unicode converters (render-markdown.nvim renders math with these)
      # from pkgs/: provides utftex
      libtexprintf
      # provides latex2text
      (python3Packages.toPythonApplication python3Packages.pylatexenc)

      # ai tools
      # Desktop versions installed by hand, outside nix, on r3rer3s-MacBook-Air
      # (in /Applications): Claude (claude-code), ChatGPT (codex), OpenCode
      # (opencode), Amp (amp-cli), Antigravity (antigravity-cli) and Grok Bot
      # (packaged below for Linux only).
      pkgs-unstable.claude-code
      # from pkgs/: upstream complete package, so the shared app-server daemon works
      codex
      # from pkgs/: upstream's release build, which also ships for macOS
      prime-agent
      pkgs-unstable.opencode
      pkgs-unstable.amp-cli
      pkgs-unstable.antigravity-cli
      # from pkgs/: the unified Grok Build TUI, which replaced the Cursor CLI
      grok-build
      # pkgs-unstable's code-cursor, on the renamed upstream build (see the let block above)
      grok-build-desktop
      pkgs-unstable.pi-coding-agent
      pkgs-unstable.devin-cli
      # pkgs-unstable's, on a newer upstream build (see the let block above)
      devin-desktop
      inputs.kimi-code.packages.${pkgs.stdenv.hostPlatform.system}.kimi-code

      # virtual machines or related
      qemu
      samba4Full
      remmina

      # torrent
      intermodal
      transmission_4

      # utilities
      (pkgs.rustPlatform.buildRustPackage {
        pname = "ttypr";
        version = "0.3.5";

        src = fetchFromGitHub {
          owner = "hotellogical05";
          repo = "ttypr";
          rev = "main";
          hash = "sha256-y6FXkNfd+4Nkus+Z6Ah2AJX9iWeXQnIDeKmuLFUZDdQ=";
        };

        cargoHash = "sha256-bmwvirAbjzD5NJDHJgbPhnNqTdfo8CWJ2JWgFEBz+2Y=";
        doCheck = false;
      })
      pkgs-unstable.sshs
      pkgs-unstable.lazygit
      pkgs-unstable.lazydocker
      pkgs-unstable.gpg-tui
      pkgs-unstable.btop-cuda
      pkgs-unstable.fastfetch
      pkgs-unstable.localsend
      mpv-unwrapped
      pkgs-unstable.google-chrome
      http-server
      ffmpeg_6
      neohtop
      youplot
      jless
      macchina
      miniserve
      ouch
      skim
      procs
      duf
      dig
      dasel
      nix-search-cli
      glow
      jql
      eva
      fend
      httpie
      xh
      asciinema
      pgcli
      rainfrog
      iredis
      litecli
      mycli
      igrep
      ngrok
      netcat
      asciidoctor
      ast-grep
      bear
      doctl
      hut
      eza
      sad
      sd
      hyperfine
      samply
      flyctl
      fzy
      gnuplot
      graphviz
      grpcurl
      kubernetes-helm
      hexyl
      minikube
      ninja
      meson
      just
      nasm
      ncdu
      dua
      dust
      nethack
      tree
      pstree
      rlwrap
      doggo
      tokei
      scc
      ccache
      sccache
      shellcheck
      tcptraceroute
      vhs
      wabt
      websocat
      wasmtime
      tidy-viewer

      # # Adds the 'hello' command to your environment. It prints a friendly
      # # "Hello, world!" when run.
      # pkgs.hello

      # # It is sometimes useful to fine-tune packages, for example, by applying
      # # overrides. You can do that directly here, just don't forget the
      # # parentheses. Maybe you want to install Nerd Fonts with a limited number of
      # # fonts?
      # (pkgs.nerdfonts.override { fonts = [ "FantasqueSansMono" ]; })

      # # You can also create simple shell scripts directly inside your
      # # configuration. For example, this adds a command 'my-hello' to your
      # # environment:
      # (pkgs.writeShellScriptBin "my-hello" ''
      #   echo "Hello, ${config.home.username}!"
      # '')
    ]
    ++ (
      if pkgs.stdenv.isLinux
      then [
        # nighly firefox
        pkgs-mozilla.${stdenv.hostPlatform.system}.firefox-nightly-bin

        # messaging
        signal-desktop
        element-desktop
        pkgs-unstable.discord
        pkgs-unstable.telegram-desktop
        pkgs-unstable.zoom-us

        # terminals
        pkgs-unstable.ghostty

        # virtual machines or related
        cifs-utils

        # reverse engineering and security
        ghidra
        charles
        # pkgs-unstable.iaito
        # pkgs-unstable.radare2
        # ida-free
        imhex
        qFlipper
        wireshark
        termshark
        mitmproxy
        mkcert
        nmap
        nss
        cutter
        yara
        burpsuite
        ffuf
        inetutils
        thc-hydra

        # ai tools
        # from our pkgs/ overlay; the .deb only ships for Linux
        chatgpt
        claude-desktop
        grok-bot

        # audio
        ardour
        audacity

        # image and video
        gimp
        shotcut
        vlc
        handbrake
        inkscape
        # hiPrio: imagemagick also ships a legacy `bin/conjure` (MSL interpreter)
        # that collides with this package's binary
        (lib.hiPrio conjure)
        imagemagick
        termshot

        # copy and paste utils for terminal
        wl-clipboard

        # android
        android-tools
        android-studio

        # decentralization
        bisq2
        tor-browser
        onionshare
        pkgs-unstable.trezor-suite
        pkgs-unstable.trezor-udev-rules
        # electrum
        # sparrow
        wasabiwallet
        kubo

        # 3D and electronics
        prusa-slicer
        pkgs-unstable.cura-appimage
        freecad-wayland
        kicad
        ngspice

        # games
        # retroarch-full
        steam
        prismlauncher
        gamescope
        gamescope-wsi

        # virtual machines or related
        pkgs-unstable.quickemu
        wineWow64Packages.stable

        # utilities
        exfat
        figma-linux
        util-linux
        lm_sensors
        resources
        youki
        lshw-gui
        dmidecode
        ulauncher
        valgrind
        kubernetes
        warp
        aflplusplus
        pkgs-unstable.pinta
        (pkgs-unstable.rustPlatform.buildRustPackage {
          pname = "rustnet";
          version = "0.8.0";

          buildInputs = [pkgs-unstable.libpcap];

          src = fetchFromGitHub {
            owner = "domcyrus";
            repo = "rustnet";
            rev = "47d9748fba4cc3543a199f17f51007284ef2a9ef";
            hash = "sha256-3WicHg3HVBKFLA9gO6vkeezXWTqz0MiBJzTLcX1mWg8=";
          };

          cargoHash = "sha256-DUndt9c8UF4H/duQWMKN1eF5ibaaVrpyRDJginpiOrE=";
          doCheck = false;
        })

        # kde packages
        kdePackages.kalgebra
        kdePackages.ktorrent
        kdePackages.kgpg
        kdePackages.kcalc
        kdePackages.kdenlive
      ]
      else [
      ]
    );

  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    # # Building this configuration will create a copy of 'dotfiles/screenrc' in
    # # the Nix store. Activating the configuration will then make '~/.screenrc' a
    # # symlink to the Nix store copy.
    # ".screenrc".source = dotfiles/screenrc;

    # # You can also set the file content immediately.
    # ".gradle/gradle.properties".text = ''
    #   org.gradle.console=verbose
    #   org.gradle.daemon.idletimeout=3600000
    # '';

    # ".emacs.d/init.el".source = config.lib.file.mkOutOfStoreSymlink ./init.el;
  };

  # Home Manager can also manage your environment variables through
  # 'home.sessionVariables'. These will be explicitly sourced when using a
  # shell provided by Home Manager. If you don't want to manage your shell
  # through Home Manager then you have to manually source 'hm-session-vars.sh'
  # located at either
  #
  #  ~/.nix-profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  ~/.local/state/nix/profiles/profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  /etc/profiles/per-user/r3rer3/etc/profile.d/hm-session-vars.sh
  #
  home.sessionVariables =
    (
      if pkgs.stdenv.isLinux
      then {
        FREETYPE_PROPERTIES = "truetype:interpreter-version=40 cff:no-stem-darkening=0 autofitter:no-stem-darkening=0";
      }
      else {}
    )
    // {
      MANPAGER = ''
        sh -c 'sed -u -e \"s/\\x1B\[[0-9;]*m//g; s/.\\x08//g\" | bat -p -lman'
      '';
    };

  programs.direnv = {
    enable = true;

    nix-direnv.enable = true;
  };

  programs.awscli = {
    enable = true;
  };

  programs.librewolf = {
    enable = pkgs.stdenv.isLinux;
    settings = {
      "privacy.clearOnShutdown.history" = false;
      "privacy.clearOnShutdown.downloads" = false;
      "webgl.disabled" = false;

      # performance
      "gfx.webrender.all" = true;
      "media.ffmpeg.vaapi.enabled" = true;
      "media.hardware-video-decoding.force-enabled" = true;
      "gfx.canvas.accelerated.cache-items" = 4096;
      "gfx.canvas.accelerated.cache-size" = 512;
      "gfx.content.skia-font-cache-size" = 20;
      "image.mem.decode_bytes_at_a_time" = 32768;
      "media.memory_cache_max_size" = 65536;
      "network.http.max-connections" = 1800;
      "network.http.max-persistent-connections-per-server" = 10;
      "network.buffer.cache.size" = 262144;
      "network.buffer.cache.count" = 128;
      "browser.sessionstore.interval" = 60000;
    };
  };

  programs.chromium = {
    enable = pkgs.stdenv.isLinux;
    commandLineArgs = chromiumPerfFlags;
  };

  programs.tmux = {
    enable = true;

    disableConfirmationPrompt = true;
    mouse = false;
    prefix = "C-a";
    keyMode = "vi";
    terminal = "alacritty";

    shell = "${pkgs.fish}/bin/fish";

    extraConfig = ''
      set-option -ga terminal-overrides ",alacritty:Tc"
      bind-key x kill-pane
      set-option -g renumber-windows on

      set-option -g status-interval 1
      set-option -g automatic-rename on
      set-option -g automatic-rename-format ' #{b:pane_current_path}'

      bind k select-pane -U
      bind j select-pane -D
      bind h select-pane -L
      bind l select-pane -R

      set -gu default-command
      set -g default-shell "${pkgs.fish}/bin/fish"
    '';

    plugins = with pkgs; [
      tmuxPlugins.sensible
      {
        plugin = tmuxPlugins.resurrect;
        extraConfig = "set -g @resurrect-strategy-nvim 'session'";
      }
      {
        plugin = tmuxPlugins.continuum;
        extraConfig = ''
          set -g @continuum-restore 'on'
          set -g @continuum-save-interval '5' # minutes
        '';
      }
      {
        plugin = tmuxPlugins.catppuccin;
        extraConfig = ''
          set -g @catppuccin_window_default_text "#W"
          set -g @catppuccin_window_current_text "#W"
        '';
      }
    ];
  };

  programs.aerc = {
    enable = true;

    extraConfig = {
      general = {
        pgp-provider = "gpg";
      };
      viewer = {
        pager = "less -R";
      };
      filters = {
        "application/pgp" = "gpg --decrypt";
        "text/plain" = "colorize";
      };
    };
  };

  programs.gpg = {
    enable = true;
    publicKeys = [];
  };

  services.gpg-agent = {
    enable = true;

    pinentry.package = pkgs.pinentry-curses;
    defaultCacheTtl = 43200;
  };

  services.ollama = {
    enable = pkgs.stdenv.isLinux;

    acceleration = "cuda";
    environmentVariables = {
      OLLAMA_MODELS = "/home/r3rer3/Projects/AdditionalProjects/ollama-models";
    };
  };

  programs.obs-studio.enable = pkgs.stdenv.isLinux;

  programs.rtorrent = {
    enable = pkgs.stdenv.isLinux;
  };

  programs.zoxide = {
    enable = true;
  };

  programs.fd = {
    enable = true;

    hidden = true;
  };

  programs.fzf = {
    enable = true;
  };

  programs.man = {
    enable = true;
  };

  programs.lsd = {
    enable = true;
  };

  programs.broot = {
    enable = true;
  };

  programs.tealdeer = {
    enable = true;
  };

  programs.navi = {
    enable = true;
  };

  programs.ripgrep = {
    enable = true;
  };

  programs.bottom = {
    enable = true;
  };

  programs.bat = {
    enable = true;
  };

  programs.jq = {
    enable = true;
  };

  # Let home-manager install and manage itself
  programs.home-manager.enable = true;

  fonts = {
    fontconfig = {
      enable = true;
      defaultFonts = {
        emoji = ["Noto Color Emoji"];
        monospace = ["Iosevka"];
        sansSerif = ["Inter"];
        serif = ["Roboto Slab"];
      };
    };
  };

  # Nicely reload system units when changing configs
  systemd.user.startServices = "sd-switch";

  # This value determines the Home Manager release that your configuration is
  # compatible with. This helps avoid breakage when a new Home Manager release
  # introduces backwards incompatible changes.
  #
  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager
  # release notes.
  home.stateVersion = "24.05";
}
