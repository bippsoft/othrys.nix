# flake/checks/plymouth-eval.nix
# CORE. What othrys.system.plymouth writes into boot.plymouth, the console
# log level, the initrd and the kernel command line, read back from evaluated
# hosts, and the theme package it hands Plymouth, built and read as files.
# A theme name, a log level and a kernel parameter all evaluate whether or
# not they are the ones the option documents, and a theme whose .plymouth
# file names a missing script only shows on a booting screen.
#
# NixOS's own plymouth module adds `splash` to the kernel command line, so
# the host with quiet off is compared with a host that turns on that module
# alone, and `splash` must appear once with quiet on. Beside the Stylix
# adapter the host must have one definition of boot.plymouth.theme for any
# theme but "stylix", since Stylix's plymouth target writes "stylix" there at
# the same priority, and a second definition of another value is a conflict.
{
  lib,
  pkgs,
  hostConfig,
  hostEval,
  mkExpectations,
  bootBase,
  stylixModules,
}: let
  nix = {
    othrys.system.nix = {
      enable = true;
      stateVersion = "26.05";
    };
  };
  host = extra: hostConfig [bootBase nix extra];

  enabled = host {othrys.system.plymouth.enable = true;};
  loud = host {
    othrys.system.plymouth = {
      enable = true;
      quiet = false;
    };
  };
  bgrt = host {
    othrys.system.plymouth = {
      enable = true;
      theme = "bgrt";
    };
  };
  breeze = host {
    othrys.system.plymouth = {
      enable = true;
      theme = "breeze";
    };
  };
  ownLevel = host {
    othrys.system.plymouth.enable = true;
    boot.consoleLogLevel = 0;
    boot.initrd.verbose = true;
  };
  off = host {};
  # NixOS's plymouth module and nothing from othrys, which is what the
  # module's kernel parameters are measured against.
  upstream = host {boot.plymouth.enable = true;};

  stylix = {
    imports = [stylixModules];
    othrys.system.stylix.enable = true;
  };
  withStylixEval = hostEval [bootBase nix stylix {othrys.system.plymouth.enable = true;}];
  withStylix = withStylixEval.config;
  themeDefs = withStylixEval.options.boot.plymouth.theme.definitionsWithLocations;
  stylixOnly = host stylix;
  stylixBgrt = host {
    imports = [stylix];
    othrys.system.plymouth = {
      enable = true;
      theme = "bgrt";
    };
  };
  stylixTheme = host {
    imports = [stylix];
    othrys.system.plymouth = {
      enable = true;
      theme = "stylix";
    };
  };

  isOthrys = p: (p.pname or null) == "plymouth-theme-othrys";
  isStylix = p: lib.getName p == "stylix-plymouth";
  othrysThemes = cfg: builtins.filter isOthrys cfg.boot.plymouth.themePackages;
  has = param: cfg: builtins.elem param cfg.boot.kernelParams;
  count = param: cfg: builtins.length (builtins.filter (p: p == param) cfg.boot.kernelParams);
  quietParams = ["quiet" "splash" "udev.log_level=3"];
  evaluates = cfg: cfg.system.build.toplevel.drvPath != null;

  theme = lib.findFirst isOthrys null enabled.boot.plymouth.themePackages;

  expectations = mkExpectations "othrys-eval-plymouth-options" {
    "a host with the module on evaluates" = evaluates enabled;
    "the module turns Plymouth on" = enabled.boot.plymouth.enable;
    "the theme is othrys by default" = enabled.boot.plymouth.theme == "othrys";
    "the othrys theme package is the one theme package" = builtins.length enabled.boot.plymouth.themePackages == 1 && othrysThemes enabled != [];
    "the console log level is 3" = enabled.boot.consoleLogLevel == 3;
    "the kernel is handed loglevel=3" = has "loglevel=3" enabled;
    "the initrd is not verbose" = enabled.boot.initrd.verbose == false;
    "the kernel command line carries quiet, splash and udev.log_level=3" = builtins.all (p: has p enabled) quietParams;

    "with quiet on splash appears once" = count "splash" enabled == 1;

    "with quiet off Plymouth is still on with the othrys theme" = loud.boot.plymouth.enable && loud.boot.plymouth.theme == "othrys" && othrysThemes loud != [];
    "with quiet off the module adds no kernel parameter of its own" = loud.boot.kernelParams == upstream.boot.kernelParams;
    "with quiet off neither quiet nor udev.log_level=3 is on the command line" = !has "quiet" loud && !has "udev.log_level=3" loud;
    "with quiet off splash appears once, from the NixOS plymouth module" = count "splash" loud == 1;
    "with quiet off the console log level stays at 4" = loud.boot.consoleLogLevel == 4;
    "with quiet off the initrd stays verbose" = loud.boot.initrd.verbose == true;

    "theme = bgrt reaches boot.plymouth.theme" = bgrt.boot.plymouth.enable && bgrt.boot.plymouth.theme == "bgrt";
    "theme = bgrt adds no othrys theme package" = othrysThemes bgrt == [];
    "theme = bgrt keeps the quiet console" = bgrt.boot.consoleLogLevel == 3 && builtins.all (p: has p bgrt) quietParams;

    "theme = breeze keeps the breeze package NixOS adds" = breeze.boot.plymouth.theme == "breeze" && builtins.any (p: lib.hasInfix "breeze" (lib.getName p)) breeze.boot.plymouth.themePackages && othrysThemes breeze == [];
    "a host sets its own console log level and initrd verbosity beside quiet" = ownLevel.boot.consoleLogLevel == 0 && ownLevel.boot.initrd.verbose == true && has "quiet" ownLevel;

    "with the module off Plymouth stays off" = off.boot.plymouth.enable == false && othrysThemes off == [];
    "with the module off the console log level is 4 and the initrd verbose" = off.boot.consoleLogLevel == 4 && off.boot.initrd.verbose == true;
    "with the module off the command line carries none of quiet, splash and udev.log_level=3" = !builtins.any (p: has p off) quietParams;

    "the host evaluates beside the Stylix adapter with Stylix on" = evaluates withStylix && withStylix.stylix.enable;
    "beside the module Stylix leaves its plymouth target off" = withStylix.stylix.targets.plymouth.enable == false;
    "beside Stylix boot.plymouth.theme has one definition, from the plymouth module" = builtins.length themeDefs == 1 && lib.hasSuffix "/modules/system/plymouth.nix" (toString (builtins.head themeDefs).file);
    "beside Stylix the theme is othrys" = withStylix.boot.plymouth.theme == "othrys";
    "beside Stylix the othrys theme package is the only one" = othrysThemes withStylix != [] && !builtins.any isStylix withStylix.boot.plymouth.themePackages;
    "with the plymouth module off the Stylix target stays on" = stylixOnly.stylix.enable && stylixOnly.stylix.targets.plymouth.enable;
    "with the plymouth module off Stylix writes its own theme" = stylixOnly.boot.plymouth.theme == "stylix";
    "beside Stylix theme = bgrt evaluates with the Stylix target off" = evaluates stylixBgrt && stylixBgrt.boot.plymouth.theme == "bgrt" && stylixBgrt.stylix.targets.plymouth.enable == false;
    "beside Stylix theme = stylix keeps the Stylix target and its package" = evaluates stylixTheme && stylixTheme.boot.plymouth.theme == "stylix" && stylixTheme.stylix.targets.plymouth.enable && builtins.any isStylix stylixTheme.boot.plymouth.themePackages;
  };
in
  # The theme package is built, and its .plymouth file and every image the
  # script loads are read from it. The script counts the frames of each
  # phase in a global, so each count is held to the files as well.
  pkgs.runCommand "othrys-eval-plymouth" {
    inherit expectations;
    theme =
      if theme == null
      then ""
      else theme;
  } ''
    fail=0
    report() {
      fail=1
      echo "eval-plymouth: $*" >&2
    }

    if [ -z "$theme" ]; then
      echo "eval-plymouth: boot.plymouth.themePackages holds no plymouth-theme-othrys" >&2
      exit 1
    fi
    dir=$theme/share/plymouth/themes/othrys
    file=$dir/othrys.plymouth
    if [ ! -f "$file" ]; then
      echo "eval-plymouth: the theme package has no $file" >&2
      exit 1
    fi

    grep -qx 'ModuleName=script' "$file" || report "$file does not say ModuleName=script"
    if grep -q '@out@' "$file"; then report "$file still holds an unsubstituted @out@"; fi

    script=$(sed -n 's/^ScriptFile=//p' "$file")
    images=$(sed -n 's/^ImageDir=//p' "$file")
    case "$script" in
      "$theme"/*) ;;
      *) report "ScriptFile '$script' is not a path in $theme" ;;
    esac
    case "$images" in
      "$theme"/*) ;;
      *) report "ImageDir '$images' is not a path in $theme" ;;
    esac
    [ -f "$script" ] || report "ScriptFile $script does not exist"
    [ -d "$images" ] || report "ImageDir $images does not exist"

    # frames <phase directory> <frame count> <name of the script's global>
    frames() {
      local i
      grep -qF "global.$3_frames = $2;" "$script" ||
        report "$script does not declare global.$3_frames = $2"
      for i in $(seq -f %03g 0 $(($2 - 1))); do
        [ -f "$images/$1/frame-$i.png" ] || report "missing $1/frame-$i.png"
      done
    }
    frames 1-assemble 36 assemble
    frames 2-dim 15 dim
    frames 3-ascent 101 ascent
    frames 4-glint 90 glint
    for f in prompt/entry.png prompt/bullet.png; do
      [ -f "$images/$f" ] || report "missing $f"
    done

    [ "$fail" -eq 0 ] || exit 1
    {
      cat "$expectations"
      echo "the othrys theme names its script and image directory, which hold 242 frames and 2 prompt images"
    } > "$out"
  ''
