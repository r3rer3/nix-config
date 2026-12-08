{
  lib,
  stdenvNoCC,
  fetchurl,
  installShellFiles,
  versionCheckHook,
}: let
  # Cursor was renamed Grok Build on 2026-11-30, and https://cursor.com/cli
  # now installs this "unified" build in place of the Cursor CLI: the Grok
  # Build TUI with Cursor's agent harness embedded. nixpkgs has neither yet,
  # its grok-build is the stock TUI from the separate cli/stable feed and its
  # cursor-cli the old Cursor CLI, so package upstream's unified binary. Bump
  # `version` and every hash together; upstream publishes the plain sha256
  # next to each binary (`nix hash convert --hash-algo sha256 --to sri <hex>`):
  #   curl -fsSL https://x.ai/cli/unified/latest
  #   curl -fsSL https://x.ai/cli/unified/agent-host-<version>-<platform>.sha256
  targets = {
    x86_64-linux = {
      platform = "linux-x86_64";
      hash = "sha256-IP/gzmdkLY4kCS7A5j164MMQjIqvgE+SkGamP1g8988=";
    };
    aarch64-darwin = {
      platform = "macos-aarch64";
      hash = "sha256-B/mqC0BIwoh4iPVBm4CL18yBu2cjdyDzIIDKbtVu9BA=";
    };
  };

  target =
    targets.${stdenvNoCC.hostPlatform.system}
    or (throw "grok-build: no unified build for ${stdenvNoCC.hostPlatform.system}");
in
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "grok-build";
    version = "2.0.15";

    src = fetchurl {
      url = "https://x.ai/cli/unified/agent-host-${finalAttrs.version}-${target.platform}";
      inherit (target) hash;
    };

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    # Keep the shipped bytes: a single static executable (static-pie on Linux,
    # Mach-O on Darwin) that carries its packed runtime as a payload.
    dontStrip = true;
    dontPatchELF = true;

    nativeBuildInputs = [installShellFiles];

    # Mirror upstream's installer (https://x.ai/cli/unified/install.sh): the
    # binary is agent-host, and grok, agent, gork and cursor-agent are sibling
    # links to it. cursor-agent is what the desktop app's `cursor agent` shim
    # runs, and what the Cursor CLI was called.
    installPhase = ''
      runHook preInstall

      install -Dm755 $src $out/bin/agent-host
      for name in grok agent gork cursor-agent; do
        ln -s agent-host $out/bin/$name
      done

      runHook postInstall
    '';

    postInstall = lib.optionalString (stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform) ''
      # keep GROK_HOME (~/.grok) inside the sandbox
      export HOME=$(mktemp -d)
      installShellCompletion --cmd grok \
        --bash <($out/bin/grok completions bash) \
        --fish <($out/bin/grok completions fish) \
        --zsh <($out/bin/grok completions zsh)
    '';

    doInstallCheck = true;
    nativeInstallCheckInputs = [versionCheckHook];

    meta = {
      description = "Grok Build TUI: xAI's terminal coding agent, the successor of the Cursor CLI";
      homepage = "https://docs.grok.com/build/overview";
      license = lib.licenses.unfree;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      mainProgram = "grok";
      platforms = builtins.attrNames targets;
    };
  })
