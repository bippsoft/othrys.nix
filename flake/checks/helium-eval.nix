# flake/checks/helium-eval.nix
# CORE. Helium's locked package, its launch arguments, persistence, registry guards and refusals
{
  lib,
  pkgs,
  inputs,
  system,
  hostConfig,
  hostEval,
  mkExpectations,
  rejectedWith,
  functioningHost,
  bootBase,
  bootCore,
  homeModules,
  accountNoHomeManager,
}: let
  host = extra: hostConfig [functioningHost extra];
  enabled = {othrys.apps.helium.enable = true;};
  plain = host enabled;
  disabled = host {};
  unmanaged = hostConfig [bootBase homeModules enabled];
  noHM = hostConfig [accountNoHomeManager enabled];
  home = cfg: cfg.home-manager.users.alice;
  installs = cfg: package: builtins.any (p: p.drvPath == package.drvPath) (home cfg).home.packages;
  onSystemPath = cfg: package: builtins.any (p: p.drvPath == package.drvPath) cfg.environment.systemPackages;
  registry = cfg: cfg.othrys.internal.homeConfig."apps.helium";

  locked = inputs.helium.packages.${system}.helium;
  args = ["--ozone-platform=wayland" "--enable-logging=stderr"];

  # An overridable package with the flake's `flags` argument records what the
  # module hands it, without building a browser. The flags are a derivation
  # attribute as well, since passthru alone leaves the drvPath unchanged.
  probe = lib.makeOverridable ({
    flags ? [],
  }:
    pkgs.runCommand "helium-check-browser" {
      inherit flags;
      passthru.receivedFlags = flags;
    } "mkdir -p $out") {};
  withArgs = host {
    imports = [enabled];
    othrys.apps.helium = {
      package = probe;
      commandLineArgs = args;
    };
  };
  lockedWithArgs = host {
    imports = [enabled];
    othrys.apps.helium.commandLineArgs = args;
  };
  # pkgs.hello takes no `flags` argument, so it stands in for a host's own
  # build of another shape.
  ownBuild = host {
    imports = [enabled];
    othrys.apps.helium.package = pkgs.hello;
  };
  # A refusal needs only the assertions, so the host is the bare core.
  ownBuildWithArgs = hostConfig [
    bootCore
    {
      othrys.apps.helium = {
        enable = true;
        package = pkgs.hello;
        commandLineArgs = args;
      };
    }
  ];

  # The element type of commandLineArgs, read from the declared option. One
  # evaluation of the option tree serves every argument below, where a host
  # per argument cost a whole NixOS evaluation each.
  argType = (hostEval [bootCore]).options.othrys.apps.helium.commandLineArgs.type.nestedTypes.elemType;
  argAccepted = argType.check;
in
  mkExpectations "othrys-eval-helium" {
    "Helium is disabled by default" = !disabled.othrys.apps.helium.enable;
    "the disabled module writes neither registry entry" = !(disabled.othrys.internal.homeConfig ? "apps.helium") && !(disabled.othrys.internal.persist ? "apps.helium");
    "the disabled module installs no Helium" = !installs disabled locked && !onSystemPath disabled locked;

    "the default package is the locked flake's helium" = plain.othrys.apps.helium.package.drvPath == locked.drvPath;
    "the enabled managed host evaluates" = plain.system.build.toplevel.drvPath != null;
    "without launch arguments the locked package is installed for the user only" = installs plain locked && !onSystemPath plain locked;
    "the default launch arguments are empty" = plain.othrys.apps.helium.commandLineArgs == [];
    "the locked package takes a flags argument" = lib.functionArgs locked.override ? flags;

    "launch arguments reach the package's flags unchanged and in order" = lib.any (p: (p.receivedFlags or null) == args) (home withArgs).home.packages;
    "the customized package replaces the original" = !installs withArgs probe;
    "launch arguments on the locked package install a rebuilt wrapper" = !installs lockedWithArgs locked && builtins.length (home lockedWithArgs).home.packages == builtins.length (home plain).home.packages;
    "a package without flags is accepted with no launch arguments" = installs ownBuild pkgs.hello && !rejectedWith "othrys.apps.helium.commandLineArgs" ownBuild;
    "a package without flags and launch arguments is rejected with the othrys option name" = rejectedWith "othrys.apps.helium.commandLineArgs" ownBuildWithArgs;

    "a one-word argument is accepted" = argAccepted "--ozone-platform=wayland";
    "an argument with a space is refused" = !argAccepted "--user-agent=Example Browser";
    "an argument with a double quote is refused" = !argAccepted "--title=\"x\"";
    "an argument with a single quote is refused" = !argAccepted "--title='x'";
    "an argument with a dollar sign is refused" = !argAccepted "--user-data-dir=$HOME/x";
    "an argument with a backslash is refused" = !argAccepted "--x=a\\b";
    "an argument with a backtick is refused" = !argAccepted "--x=`id`";
    "an empty argument is refused" = !argAccepted "";

    "the profile is registered for persistence at mode 0700" =
      plain.othrys.internal.persist."apps.helium".user.directories
      == [
        {
          directory = ".config/net.imput.helium";
          mode = "0700";
        }
      ];

    "an unmanaged host materializes no Home Manager user" = unmanaged.home-manager.users == {} && !unmanaged.othrys.system.users.homeManaged;
    "an unmanaged host keeps the contribution in the registry" = (registry unmanaged).home.packages != [] && !onSystemPath unmanaged locked;
    "an account without Home Manager evaluates with Helium enabled" = noHM.system.build.toplevel.drvPath != null && !(noHM ? home-manager);
    "an account without Home Manager installs no system browser" = !onSystemPath noHM locked;
  }
