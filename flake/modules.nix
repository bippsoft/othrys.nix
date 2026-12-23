# flake/modules.nix
# Exports nixosModules for use by other flakes.
#
# `default` aggregates the entire module tree (system, theme, desktop,
# hardware, services, apps). Every reusable infrastructure module (system,
# theme, desktop, hardware, services) is also exported individually below so a
# consumer can import just one without the whole tree. App modules
# (modules/apps/**) are personal-workflow-shaped and reachable only via
# `default`.
#
# `default` leaves five exports out, since each writes into the option
# namespace of an upstream flake that a host may not use. `home` hands the
# per-user registry to Home Manager, `stylix` is the adapter between
# othrys.theme and Stylix, `disko` is the disk layout, `secrets` is the
# sops-nix plumbing and `impermanence` hands the persistence registry to the
# impermanence module. A host imports each together with the upstream module
# it configures, or imports neither. `default` on its own writes into no
# upstream namespace, so a host built from it alone imports nothing else.
#
# `wsl` is a sixth export of that kind, which hands a host to NixOS-WSL. It
# stays out of `full` as well, since a WSL distro and a host booted from its
# own disk exclude each other.
#
# `full` is `default` with all five, and with the five upstream modules from
# this flake's own lock. A host that wants everything imports that one module.
#
# Rule when adding a module. If it lives outside modules/apps/, add an
# individual export here. The `eval-exports` check (flake/checks/) lists the
# tree and fails when a module file is missing from this list or an export
# points at a file that no longer exists.
#
# An individual export is one file, and most of them read options declared
# in other files. The primary user and the Home Manager registry come from
# system/user.nix and system/users.nix, the persist root from
# system/ephemeral-root.nix, the persistence registry from
# system/persistence.nix, the default editor from system/shell, the
# graphical signal from desktop/graphical.nix and the notification hook from
# services/notify.nix. The palette and fonts come from theme/default.nix.
# Import `system` beside any individual export, `theme` beside one that draws
# colour, and `desktop` beside a desktop or hardware one, or use `default`.
#
# A module that nix-darwin will implement too is split in two. `X.nix`
# declares the options and `X.nixos.nix` imports it and holds the NixOS
# writes, so the individual export names `X.nixos.nix`, and a darwin
# implementation can import the same option file without them.
#
# Six exports are wrapped in `withArgs` below, which are `system`, `desktop`,
# `nix`, `secrets`, `hyprland` and `ashell`. Their files take the
# `othrysInputs` or `inputs` module argument, and the wrapper supplies it.
#
# Usage from another flake, see docs/src/architecture/host-configuration.md:
#   inputs.othrys.nixosModules.full
#   inputs.othrys.nixosModules.default
#   inputs.othrys.nixosModules.system
#   inputs.othrys.nixosModules.tailscale
{
  config,
  inputs,
  ...
}: let
  # What the modules take from this flake's own lock, as module arguments.
  # A module can only reach flake inputs through an argument, and reading them
  # from the consumer's `inputs` made every consuming flake declare an input
  # named `ashell`, `hyprland`, `nixvim`, `nix-index-database`, `llm-agents`,
  # `paseo-direnv`, `floorp` and `helium`. Only the eight the modules use are
  # named, so a module cannot grow a dependency on another input unnoticed.
  #
  # `inputs` is given an empty default beside them. modules/system/nix.nixos.nix
  # reads the consumer's `inputs.nixpkgs` and modules/system/secrets.nix the
  # consumer's optional `inputs.secrets`, both through specialArgs, and a
  # consumer who passes no specialArgs would otherwise fail on the missing
  # argument before either `or` fallback is reached. A specialArg of the same
  # name takes precedence over this default.
  #
  # The `key` makes the module system keep one copy when a host imports
  # several exports that carry this module.
  args = {
    key = "othrys.nix/flake/modules.nix#args";
    _module.args = {
      othrysInputs = {inherit (inputs) ashell hyprland nixvim nix-index-database llm-agents paseo-direnv floorp helium;};
      inputs = inputs.nixpkgs.lib.mkDefault {};
    };
  };

  # An individual export whose file, or a file below it, takes `othrysInputs`
  # or `inputs`. `default` is not on the import path of an individual export,
  # so the export carries the arguments itself.
  withArgs = path: {imports = [args path];};

  # Aggregate of the module tree. Injects this flake's own source as the
  # `othrysSelf` module arg for modules that build from it (services/docs.nix),
  # so consumers don't need to thread it through specialArgs.
  #
  # niri-flake's module is imported here and not inside the tree. An import
  # is evaluated on every host, and a module argument cannot be read in
  # `imports`, so importing it from modules/ made every consumer declare a
  # niri input whether or not they used niri. Here it comes from this
  # flake's own lock.
  #
  # The `key` keeps one copy on a host that imports `default` and `full`
  # together, since `full` imports this module and `othrysSelf` takes one
  # definition.
  default = {
    key = "othrys.nix/flake/modules.nix#default";
    imports = [
      args
      ../modules
      inputs.niri.nixosModules.niri
    ];
    _module.args.othrysSelf = inputs.self;
  };

  # The darwin tree, published as flake.modules.darwin.default. nix-darwin
  # refuses a write to an option it does not declare, so this names files
  # rather than the category directories, whose default.nix files are the
  # NixOS tree. The persistence registry is declared and read by nothing,
  # since darwin has no impermanence, so the apps that name their state still
  # evaluate. Each module is the darwin implementation of a split module or
  # a file whose writes nix-darwin declares as well, such as the theme's
  # fonts.packages and assertions. It imports no
  # module of an upstream flake, so a darwin host built from it alone imports
  # nothing else.
  #
  # flake.modules wraps an export to set its class and its file and gives it
  # no `key`, so the key here keeps one copy on a host that imports this
  # export through two names or two aggregates.
  darwinDefault = {
    key = "othrys.nix/flake/modules.nix#darwin-default";
    imports = [
      args
      ../modules/system/user.nix
      ../modules/system/users.darwin.nix
      ../modules/system/nix.darwin.nix
      ../modules/system/git.darwin.nix
      ../modules/system/locale.darwin.nix
      ../modules/system/shell/editor.darwin.nix
      ../modules/system/shell/bash.nix
      ../modules/system/shell/zsh.darwin.nix
      ../modules/system/shell/starship.nix
      ../modules/system/persistence.nix
      ../modules/desktop/graphical.darwin.nix
      ../modules/theme
      ../modules/services/ssh.darwin.nix
      ../modules/services/tailscale.darwin.nix
      ../modules/services/mosh.darwin.nix
      ../modules/services/security/yubikey.darwin.nix

      # The apps that build for darwin. They write the othrys registries and
      # options nix-darwin declares as well, such as assertions.
      # Their Home Manager configuration reaches the user through `home`.
      ../modules/apps/cli/gh.nix
      ../modules/apps/cli/senpai.nix
      ../modules/apps/cli/tmux.nix
      ../modules/apps/cli/yazi.nix
      ../modules/apps/cli/comma.nix
      ../modules/apps/cli/nixvim
      ../modules/apps/cli/ai/shared.nix
      ../modules/apps/cli/ai/project-environment.nix
      ../modules/apps/cli/ai/mcp
      ../modules/apps/cli/ai/claude-code.nix
      ../modules/apps/cli/ai/codex.nix
      ../modules/apps/cli/ai/ollama.darwin.nix
      ../modules/apps/cli/ai/t3code.darwin.nix
      ../modules/apps/cli/ai/paseo.darwin.nix
      ../modules/apps/languages
      ../modules/apps/gui/ghostty.darwin.nix
      ../modules/apps/gui/kitty.nix
      ../modules/apps/gui/mpv.nix
      ../modules/apps/gui/vscode
      ../modules/apps/gui/idea.nix
      ../modules/apps/gui/signal.nix
    ];
    _module.args.othrysSelf = inputs.self;
  };
in {
  # flake-parts declares no darwinModules option, so the darwin exports live
  # under flake.modules, which sets each module's class, and darwinModules
  # names the same set for a consumer that looks for it there.
  flake.modules.darwin = {
    default = darwinDefault;

    # The Home Manager adapter, the same file as nixosModules.home, since
    # every option it writes is one Home Manager's darwin module declares as
    # well. A host imports it together with the darwinModules.home-manager of
    # the home-manager flake.
    home = ../modules/system/home.nix;

    # The Stylix adapter, which a host imports together with the
    # darwinModules.stylix of the stylix flake. Stylix themes little at the
    # system level on darwin, so the host imports `home` as well.
    stylix = ../modules/theme/stylix.darwin.nix;

    # The sops-nix plumbing, which a host imports together with the
    # darwinModules.sops of the sops-nix flake. It reads the consumer's
    # optional `secrets` input, so it carries the module arguments.
    secrets = withArgs ../modules/system/secrets.darwin.nix;

    # `default`, the three adapters and the upstream module each configures,
    # on the terms of nixosModules.full. The `key` keeps one copy on a host
    # that imports it through both names.
    full = {
      key = "othrys.nix/flake/modules.nix#darwin-full";
      imports = [
        darwinDefault
        ../modules/system/home.nix
        ../modules/system/secrets.darwin.nix
        ../modules/theme/stylix.darwin.nix
        inputs.home-manager.darwinModules.home-manager
        inputs.sops-nix.darwinModules.sops
        inputs.stylix.darwinModules.stylix
      ];
    };
  };
  flake.darwinModules = config.flake.modules.darwin;

  flake.nixosModules = {
    inherit default;

    # `default`, the five exports it leaves out and the upstream module each
    # of them configures. The name says what it holds, which is everything
    # this flake exports for a host, while `default` stays the tree that
    # needs no upstream module.
    #
    # The upstream modules come from this flake's own lock, on the terms of
    # niri-flake's module above. All five are inputs of this flake already,
    # so a consumer's lock holds them whichever export the host imports, and
    # a flake input is fetched only when something reads it. A host that
    # imports `default` alone therefore fetches none of them, and a host that
    # imports `full` declares no input beside othrys and nixpkgs.
    #
    # A host that imports `full` imports none of the five upstream modules
    # itself, since two revisions of one module declare every option twice.
    # A consumer who wants another revision makes this flake's input follow
    # their own, as in `inputs.othrys.inputs.home-manager.follows`.
    full = {
      imports = [
        default
        ../modules/system/home.nix
        ../modules/system/impermanence.nix
        ../modules/system/disko.nix
        ../modules/system/secrets.nixos.nix
        ../modules/theme/stylix.nixos.nix
        inputs.home-manager.nixosModules.home-manager
        inputs.impermanence.nixosModules.impermanence
        inputs.disko.nixosModules.disko
        inputs.sops-nix.nixosModules.sops
        inputs.stylix.nixosModules.stylix
      ];
    };

    # The option-declaring groups, imported beside an individual export.
    system = withArgs ../modules/system;
    theme = ../modules/theme;
    desktop = withArgs ../modules/desktop;

    # The Home Manager adapter, which `default` and `system` do not import. A
    # host with a managed user imports this and the Home Manager module
    # together. The registry it reads and the options beside it are in
    # `users`, part of `system`, and it reads the enable flag of `nix`.
    home = ../modules/system/home.nix;

    # The Stylix adapter, which `default` does not import. A host that wants
    # Stylix imports this and the Stylix module together.
    stylix = ../modules/theme/stylix.nixos.nix;

    # The disk layout and the sops-nix plumbing, which `default` and `system`
    # do not import either. A host that wants the layout imports `disko` and
    # the disko module together, and one that wants the plumbing imports
    # `secrets` and the sops-nix module together. Both read options the
    # `system` group declares.
    disko = ../modules/system/disko.nix;
    secrets = withArgs ../modules/system/secrets.nixos.nix;

    # The NixOS-WSL adapter, left out of `default`, `system` and `full`. A
    # host that runs as a WSL distro imports this and the NixOS-WSL module
    # together. It reads options the `system` group declares.
    wsl = ../modules/system/wsl.nix;

    # The impermanence adapter, left out of `default` and `system` on the same
    # terms. A host with an ephemeral root imports this and the impermanence
    # module together. The options it reads and the root wipe are in
    # `ephemeral-root`, and the registry it reads is in `persistence`, both
    # part of `system`.
    impermanence = ../modules/system/impermanence.nix;

    # System fundamentals
    locale = ../modules/system/locale.nixos.nix;
    user = ../modules/system/user.nix;
    users = ../modules/system/users.nixos.nix;
    nix = withArgs ../modules/system/nix.nixos.nix;
    kernel = ../modules/system/kernel.nix;
    hardening = ../modules/system/hardening.nix;
    networking = ../modules/system/networking.nix;
    ephemeral-root = ../modules/system/ephemeral-root.nix;
    persistence = ../modules/system/persistence.nixos.nix;
    bootloader = ../modules/system/bootloader.nix;
    plymouth = ../modules/system/plymouth.nix;
    git = ../modules/system/git.nixos.nix;
    auto-upgrade = ../modules/system/auto-upgrade.nix;

    # Desktop environment and compositors
    hyprland = withArgs ../modules/desktop/compositors/hyprland.nix;
    niri = ../modules/desktop/compositors/niri.nix;
    uwsm = ../modules/desktop/uwsm.nix;
    login = ../modules/desktop/login.nix;
    idle = ../modules/desktop/idle.nix;
    night-light = ../modules/desktop/night-light.nix;
    keyring = ../modules/desktop/keyring.nix;
    wallpaper = ../modules/desktop/wallpaper.nix;
    ashell = withArgs ../modules/desktop/ashell;
    vicinae = ../modules/desktop/vicinae.nix;
    graphical = ../modules/desktop/graphical.nix;

    # Hardware-specific
    audio = ../modules/hardware/audio.nix;
    cpu = ../modules/hardware/cpu.nix;
    bluetooth = ../modules/hardware/wireless/bluetooth.nix;
    wifi = ../modules/hardware/wireless/wifi.nix;
    nvidia = ../modules/hardware/graphics/nvidia.nix;
    nvidia-prime = ../modules/hardware/graphics/prime.nix;
    shader-cache = ../modules/hardware/graphics/shader-cache.nix;
    laptop = ../modules/hardware/laptop/default.nix;
    powerspec-1710 = ../modules/hardware/laptop/powerspec-1710.nix;
    scanner = ../modules/hardware/scanner.nix;
    ntsync = ../modules/hardware/ntsync.nix;
    smart = ../modules/hardware/smart.nix;
    tablet = ../modules/hardware/tablet.nix;
    ups = ../modules/hardware/ups.nix;
    usb = ../modules/hardware/usb.nix;
    webcam = ../modules/hardware/webcam.nix;

    # Background services
    printing = ../modules/services/printing.nix;
    ssh = ../modules/services/ssh.nixos.nix;
    tailscale = ../modules/services/tailscale.nixos.nix;
    mosh = ../modules/services/mosh.nixos.nix;
    headscale = ../modules/services/headscale.nix;
    monitoring = ../modules/services/monitoring.nix;
    alerting = ../modules/services/alerting.nix;
    notify = ../modules/services/notify.nix;
    ntfy = ../modules/services/ntfy.nix;
    grafana = ../modules/services/grafana.nix;
    victoriametrics = ../modules/services/victoriametrics.nix;
    victorialogs = ../modules/services/victorialogs.nix;
    scrutiny = ../modules/services/scrutiny.nix;
    wireguard = ../modules/services/wireguard.nix;
    ddns = ../modules/services/ddns.nix;
    firewall = ../modules/services/firewall.nix;
    router = ../modules/services/router.nix;
    suricata = ../modules/services/suricata.nix;
    kea = ../modules/services/kea.nix;
    unbound = ../modules/services/unbound.nix;
    restic = ../modules/services/restic.nix;
    traefik = ../modules/services/traefik.nix;
    soju = ../modules/services/soju.nix;
    docs = ../modules/services/docs.nix;
    virtualcamera = ../modules/services/virtualcamera.nix;
    automount = ../modules/services/automount.nix;
    mounts-disks = ../modules/services/mounts/disks.nix;
    mounts-cifs = ../modules/services/mounts/cifs.nix;

    # Containerization
    docker = ../modules/services/containerization/docker.nix;
    podman = ../modules/services/containerization/podman.nix;
    k3s = ../modules/services/containerization/k3s.nix;

    # Security features
    sudo = ../modules/services/security/sudo.nix;
    polkit = ../modules/services/security/polkit.nix;
    yubikey = ../modules/services/security/yubikey.nixos.nix;
    fail2ban = ../modules/services/security/fail2ban.nix;
    crowdsec = ../modules/services/security/crowdsec.nix;

    # Shell environment
    shell = ../modules/system/shell;
    bash = ../modules/system/shell/bash.nix;
    zsh = ../modules/system/shell/zsh.nixos.nix;
    editor = ../modules/system/shell/editor.nixos.nix;
    starship = ../modules/system/shell/starship.nix;
  };
}
