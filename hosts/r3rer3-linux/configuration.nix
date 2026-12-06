# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).
{
  inputs,
  lib,
  config,
  pkgs,
  ...
}: {
  # You can import other NixOS modules here
  imports = [
    # If you want to use modules your own flake exports (from modules/nixos):
    # outputs.nixosModules.example

    # Or modules from other flakes (such as nixos-hardware):
    # inputs.hardware.nixosModules.common-cpu-amd
    # inputs.hardware.nixosModules.common-ssd

    # You can also split up your configuration and import pieces of it here:
    # ./users.nix

    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  nix = let
    flakeInputs = lib.filterAttrs (_: lib.isType "flake") inputs;
  in {
    settings = {
      # Enable flakes and new 'nix' command
      experimental-features = "nix-command flakes";
      # Opinionated: disable global registry
      #flake-registry = "";
      # Workaround for https://github.com/NixOS/nix/issues/9574
      nix-path = config.nix.nixPath;

      auto-optimise-store = true;

      trusted-users = ["r3rer3"];

      substituters = [
        "https://nix-community.cachix.org"
        "https://nvim-treesitter-main.cachix.org"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "nvim-treesitter-main.cachix.org-1:cbwE6blfW5+BkXXyeAXoVSu1gliqPLHo2m98E4hWfZQ="
      ];
    };

    # Opinionated: disable channels
    channel.enable = false;

    # Opinionated: make flake registry and nix path match flake inputs
    registry = lib.mapAttrs (_: flake: {inherit flake;}) flakeInputs;
    nixPath = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;

    gc = {
      automatic = true;
      dates = "daily";
      options = "--delete-older-than 3d";
    };

    extraOptions = ''
      # plugin-files = ${pkgs.nix-doc}/lib/libnix_doc_plugin.so
    '';
  };

  # emulate systems
  boot.binfmt.emulatedSystems = [
    "aarch64-linux"
  ];

  # Bootloader
  boot.loader = {
    systemd-boot = {
      enable = true;
      # /boot is a 100M ESP and each generation's kernel + initrd is ~40M,
      # so at most 2 generations fit
      configurationLimit = 2;
    };
    efi.canTouchEfiVariables = true;
  };

  # Networking
  networking = {
    hostName = "r3rer3-linux"; # define your hostname
    # wireless.enable = true;  # Enables wireless support via wpa_supplicant.

    # Configure network proxy if necessary
    # proxy.default = "http://user:password@proxy:port/";
    # proxy.noProxy = "127.0.0.1,localhost,internal.domain";

    # Enable networking
    networkmanager.enable = true;
  };

  # Set your time zone.
  time.timeZone = "America/Los_Angeles";

  # i18n
  i18n = {
    # Select internationalisation properties.
    defaultLocale = "en_US.UTF-8";

    extraLocaleSettings = {
      LC_ADDRESS = "en_US.UTF-8";
      LC_IDENTIFICATION = "en_US.UTF-8";
      LC_MEASUREMENT = "en_US.UTF-8";
      LC_MONETARY = "en_US.UTF-8";
      LC_NAME = "en_US.UTF-8";
      LC_NUMERIC = "en_US.UTF-8";
      LC_PAPER = "en_US.UTF-8";
      LC_TELEPHONE = "en_US.UTF-8";
      LC_TIME = "en_US.UTF-8";
    };
  };

  fonts.packages =
    (builtins.filter pkgs.lib.isDerivation (builtins.attrValues pkgs.nerd-fonts))
    ++ (with pkgs; [
      inter
      monaspace
      noto-fonts-color-emoji
      roboto
      newcomputermodern
      eb-garamond
    ]);

  # Hardware
  hardware = {
    ledger.enable = true;

    # enable graphics driver
    graphics = {
      enable = true;
      enable32Bit = true;

      # VA-API on NVIDIA so browsers can hardware-decode video
      extraPackages = [pkgs.nvidia-vaapi-driver];
    };

    nvidia-container-toolkit.enable = true;

    # config nvidia
    nvidia = {
      # modesetting is required
      modesetting.enable = true;

      # Nvidia power management. Experimental, and can cause sleep/suspend to fail.
      # Enable this if you have graphical corruption issues or application crashes after waking
      # up from sleep. This fixes it by saving the entire VRAM memory to /tmp/ instead
      # of just the bare essentials.
      powerManagement.enable = true;

      # Fine-grained power management. Turns off GPU when not in use.
      # Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = false;

      # Use the NVidia open source kernel module (not to be confused with the
      # independent third-party "nouveau" open source driver).
      # Support is limited to the Turing and later architectures. Full list of
      # supported GPUs is at:
      # https://github.com/NVIDIA/open-gpu-kernel-modules#compatible-gpus
      # Only available from driver 515.43.04+
      # Currently "beta quality", so false is currently the recommended setting.
      open = true;

      # Enable the Nvidia settings menu,
      # accessible via `nvidia-settings`.
      nvidiaSettings = true;

      package = config.boot.kernelPackages.nvidiaPackages.stable;
    };
  };

  # Trezor
  # services.trezord.enable = true;
  # services.trezord.emulator.enable = true;

  # X server
  services.xserver = {
    # Enable the X11 windowing system.
    # You can disable this if you're only using the Wayland session.
    enable = false;

    # load "nvidia" driver for Xorg and Wayland
    videoDrivers = ["nvidia"];

    xkb = {
      variant = "";
      # Configure keymap in X11
      layout = "us";
    };
  };

  # Enable the KDE Plasma Desktop Environment.
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # enable printer auto-discovery
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;

    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;

    wireplumber.extraConfig = {
      "99-nvidia-hdmi-output" = {
        "monitor.alsa.rules" = [
          {
            matches = [
              {"node.name" = "~alsa_output.pci-0000_01_00.1.hdmi.*";}
            ];
            actions = {
              update-props = {
                "session.suspend-timeout-seconds" = 0;
                "node.always-process" = true;
                "priority.session" = 2000;
              };
            };
          }
        ];
      };
    };
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.r3rer3 = {
    isNormalUser = true;
    linger = true; # Keep the personal Rex server running between logins.
    description = "r3rer3";
    extraGroups = ["networkmanager" "wheel" "libvirtd"];
    packages = with pkgs; [
      kdePackages.kate
    ];
    # the login shell, which is what remote sessions start: Tailscale SSH and
    # Rex terminals both read it from passwd
    shell = pkgs.fish;
  };

  # a fish login shell gets the NixOS environment from /etc/fish, which only
  # this option writes; home-manager's programs.fish covers the user's own config
  programs.fish.enable = true;

  # 1password
  programs._1password = {enable = true;};
  programs._1password-gui = {
    enable = true;
    # this makes system auth etc. work properly
    polkitPolicyOwners = ["r3rer3"];
  };

  # install firefox.
  programs.firefox.enable = true;

  # install partition manager
  programs.partition-manager.enable = true;

  # be able to run appimage programs
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  # enable nix-ld
  programs.nix-ld.enable = true;

  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  environment.sessionVariables.WLR_NO_HARDWARE_CURSORS = "1";
  environment.sessionVariables.LIBVA_DRIVER_NAME = "nvidia";
  environment.sessionVariables.NVD_BACKEND = "direct";

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    vim
    curl
    wget
    unzip
    home-manager
    nix-doc
    pavucontrol
    libreoffice-qt6
    man-pages
    man-pages-posix

    fhs-env
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # flatpak
  services.flatpak.enable = true;

  # ollama ui
  services.nextjs-ollama-llm-ui = {
    enable = true;
    port = 4233;
  };

  # tor and snowflake
  services.tor = {
    enable = true;
    client = {
      enable = true;
    };
  };

  services.snowflake-proxy = {
    enable = true;
  };

  # i2p
  services.i2p = {
    enable = true;
  };

  # docker
  virtualisation.docker = {
    enable = true;

    rootless = {
      enable = true;
      setSocketVariable = true;
    };
  };

  # virt-manager
  virtualisation.libvirtd.enable = true;
  programs.virt-manager.enable = true;

  # vpn
  services.mullvad-vpn = {
    enable = true;
    package = pkgs.mullvad-vpn;
  };

  services.tailscale = {
    enable = true;
    extraSetFlags = ["--ssh" "--shields-up=false"];
  };

  home-manager.users.r3rer3 = {
    imports = [inputs.rex.homeManagerModules.default];
    services.rex = {
      enable = true;
      # Use this host's existing Tailscale identity and require its owner.
      extraListen = ["tailnet://:7297"];
    };
  };

  # Tailscale SSH's remote login uses this PAM service.
  security.pam.services.remote = {
    startSession = true;
  };

  services.udev = {
    enable = true;

    packages = [
      (pkgs.writeTextFile {
        name = "sipeed-udev-rules";
        destination = "/etc/udev/rules.d/70-sipeed.rules";
        text = ''
          SUBSYSTEM=="usb", ATTR{idVendor}=="0403", ATTR{idProduct}=="6010", TAG+="uaccess"
          SUBSYSTEM=="usb", ATTR{idVendor}=="0403", ATTR{idProduct}=="6014", TAG+="uaccess"
          SUBSYSTEM=="tty", ATTRS{idVendor}=="0403", ATTRS{idProduct}=="6010", TAG+="uaccess"
        '';
      })
    ];
  };

  # Open ports in the firewall.
  networking.firewall = {
    enable = true;
    interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [7297];

    extraCommands = ''
    '';
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.05"; # Did you read the comment?
}
