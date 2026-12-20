# modules/apps/gui/gaming/deadlock-mod-manager.nix
# Deadlock Mod Manager, the GameBanana mod manager for Valve's Deadlock
{
  pkgs,
  lib,
  config,
  ...
}: let
  cfg = config.othrys.apps.gaming.deadlock-mod-manager;
in {
  options.othrys.apps.gaming.deadlock-mod-manager = {
    enable = lib.mkEnableOption "Deadlock Mod Manager";

    package = lib.mkPackageOption pkgs "deadlock-mod-manager" {
      extraDescription = ''
        `pkgs.deadlock-mod-manager-cef` renders with upstream's CEF runtime
        in place of WebKitGTK.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # The manager finds Deadlock in the Steam library and starts it through
    # Steam, so it has nothing to manage on a host without Steam.
    assertions = [
      {
        assertion = config.othrys.apps.gaming.steam.enable;
        message = "othrys.apps.gaming.deadlock-mod-manager requires othrys.apps.gaming.steam.enable = true. Deadlock is found in the Steam library and launched through Steam.";
      }
    ];

    # Tauri keeps the state store, the downloaded mods, the session records
    # and the WebKitGTK local storage that holds the OIDC session in one
    # directory named after the app identifier. The mods it installs into
    # the game survive with the Steam tree, so without this the manager
    # forgets what it put there.
    othrys.internal.persist."apps.gaming.deadlock-mod-manager" = {
      user.directories = [
        {
          directory = ".local/share/dev.stormix.deadlock-mod-manager";
          mode = "0700";
        }
      ];
    };

    othrys.internal.homeConfig."apps.gaming.deadlock-mod-manager" = {
      home.packages = [cfg.package];
    };
  };
}
