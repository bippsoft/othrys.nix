# modules/system/plymouth.nix
# Plymouth boot splash with the othrys theme and a quiet console during boot
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.othrys.system.plymouth;

  # The othrys script theme. The script and frames live in plymouth-theme/,
  # and the .plymouth file names them by their path in this package. The
  # NixOS plymouth module rewrites that path when it copies the theme into
  # the initrd.
  theme = pkgs.stdenvNoCC.mkDerivation {
    pname = "plymouth-theme-othrys";
    version = "1";
    src = ./plymouth-theme;
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      dir=$out/share/plymouth/themes/othrys
      mkdir -p "$dir"
      cp -r images othrys.script "$dir"/
      substitute othrys.plymouth "$dir"/othrys.plymouth --subst-var out
      runHook postInstall
    '';
  };
in {
  # ANCHOR: plymouth-options
  options.othrys.system.plymouth = {
    enable = lib.mkEnableOption "the Plymouth boot splash";

    theme = lib.mkOption {
      type = lib.types.str;
      default = "othrys";
      example = "bgrt";
      description = ''
        The Plymouth theme, written to `boot.plymouth.theme`. `"othrys"` is
        the theme this module packages, an animation of the othrys mark with
        a passphrase prompt for a LUKS unlock. Any other name is a theme the
        host adds to `boot.plymouth.themePackages` itself, one that ships
        with Plymouth, such as `"bgrt"` or `"spinner"`, or `"breeze"`, which
        NixOS packages on its own.
      '';
    };

    quiet = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Keep kernel, initrd and udev messages from drawing over the splash.
        Sets `boot.consoleLogLevel = 3`, `boot.initrd.verbose = false` and the
        `quiet` and `udev.log_level=3` kernel parameters. The messages still
        reach the journal. The log level and initrd verbosity are defaults a
        host can override. `splash` comes from the NixOS plymouth module
        either way.
      '';
    };
  };
  # ANCHOR_END: plymouth-options

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      boot.plymouth = {
        enable = true;
        inherit (cfg) theme;
        # A definition here replaces the NixOS default, which adds the breeze
        # package for theme = "breeze", so nothing is written for any theme
        # but othrys.
        themePackages = lib.mkIf (cfg.theme == "othrys") [theme];
      };
    }

    # NixOS adds `splash` itself whenever boot.plymouth is on.
    (lib.mkIf cfg.quiet {
      # Defaults, so a host can still pick its own level and keep the rest.
      boot.consoleLogLevel = lib.mkDefault 3;
      boot.initrd.verbose = lib.mkDefault false;
      boot.kernelParams = [
        "quiet"
        "udev.log_level=3"
      ];
    })
  ]);
}
