# modules/apps/gui/helium.nix
# Helium, a Chromium-based browser, for the primary user from its packaging flake
{
  config,
  lib,
  pkgs,
  othrysInputs,
  ...
}: let
  cfg = config.othrys.apps.helium;

  # The flake's package takes its launch arguments as a `flags` argument and
  # writes them into its wrapper script, so a package that is not a
  # callPackage result with that argument cannot carry them.
  takesFlags = cfg.package ? override && lib.functionArgs cfg.package.override ? flags;

  package =
    if cfg.commandLineArgs == []
    then cfg.package
    else cfg.package.override {flags = cfg.commandLineArgs;};
in {
  # ANCHOR: helium-options
  options.othrys.apps.helium = {
    enable = lib.mkEnableOption "Helium browser";

    default = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Make Helium the browser `othrys.desktop.defaultBrowser` names, ahead of the other enabled browser modules. At most one browser module sets it, and only an enabled one.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = othrysInputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.helium;
      defaultText = lib.literalMD "the `helium` package of the nix-flake-helium-browser flake this library locks";
      description = ''
        The Helium package, installed for the primary user. Nixpkgs carries
        no Helium, so the default comes from a packaging flake that repacks
        the upstream release for x86_64-linux and aarch64-linux. A
        replacement that takes no `flags` argument through `override` works
        only while `commandLineArgs` is empty.
      '';
    };

    commandLineArgs = lib.mkOption {
      # The wrapper splits its added flags on whitespace and the shell reads
      # quotes and `$` in them, so an argument holding any of those would
      # reach the browser changed or in pieces.
      type = lib.types.listOf (lib.types.strMatching "[^[:space:]\"'`$\\]+");
      default = [];
      example = ["--ozone-platform=wayland"];
      description = "Launch arguments written into the package's wrapper. Each argument is one word with no quotes, backslash or `$`. Empty leaves browser and GPU detection unchanged.";
    };
  };
  # ANCHOR_END: helium-options

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.commandLineArgs == [] || takesFlags;
        message = "othrys.apps.helium.commandLineArgs needs othrys.apps.helium.package to take a `flags` argument through `override`, as the default package does. Empty the list or use that package.";
      }
    ];

    othrys.internal.persist."apps.helium" = {
      user.directories = [
        {
          directory = ".config/net.imput.helium";
          mode = "0700";
        }
      ];
    };

    othrys.internal.homeConfig."apps.helium" = {
      home.packages = [package];
    };
  };
}
