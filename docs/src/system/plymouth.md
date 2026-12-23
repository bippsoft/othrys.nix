# Plymouth Boot Splash

**Platforms:** NixOS only.

`othrys.system.plymouth` turns on Plymouth with the othrys theme, an animation
of the othrys mark that also draws the passphrase prompt for an encrypted root.
The module sets nothing until `enable` is on. It writes `boot.plymouth` and,
with `quiet` on, the console log settings that keep boot messages off the
splash.

## Configuration

A host enables the module and keeps the defaults, which are `theme = "othrys"`
and `quiet = true`.

```nix
othrys.system.plymouth.enable = true;
```

## The othrys Theme

The screen background is `#16181d`. On boot the mark assembles, dims, and then
fills from its base to its summit as Plymouth's boot progress estimate rises.
The fill advances one frame at a time towards the latest estimate, so it moves
smoothly when the estimate jumps, and it never moves back.

When the initrd asks for a passphrase, such as the LUKS unlock that
`othrys.system.disko.luks` sets up, the mark moves up, a glint loops across it,
and an entry field appears below it. The field shows one bullet per typed
character and draws at most 11. The prompt text sits below the field. A
question that is not a passphrase uses the same layout with its text and no
bullets. Once the prompt is answered the mark returns to its place.

Messages from systemd and the initrd, such as fsck progress, appear below the
mark until they are hidden. Shutdown and reboot play the assembly in reverse
and hold on its empty first frame.

The frames are 512 x 512 sprites drawn at 30 frames per second, 242 in all
across the assembly, dim, ascent and glint. The script loads each frame when it
is shown and drops it when the next one replaces it, since holding every
decoded frame costs about 240 MB in the initrd.

## Quiet Boot

With `quiet` on, the module sets `boot.consoleLogLevel = 3` and the `quiet`
and `udev.log_level=3` kernel parameters. `quiet` also keeps systemd's status
lines off the screen, in the systemd initrd and after it. The messages still
reach the journal. With `quiet = false` the module sets none of these, and the
console stays verbose behind the splash. The log level is a default, so a host
can set its own and keep the kernel parameters. The `splash` parameter comes from the NixOS
plymouth module whenever `boot.plymouth.enable` is on, so the module does not
add it again.

## Other Themes

Any `theme` other than `"othrys"` is written to `boot.plymouth.theme` as it
is, and the module adds no theme package. The name is either a theme the host
adds to `boot.plymouth.themePackages` itself, one that ships with Plymouth,
such as `"bgrt"` or `"spinner"`, or `"breeze"`, whose package NixOS adds on
its own.

## Stylix

With the Stylix adapter, `nixosModules.stylix`, on, `stylix.targets.plymouth`
writes `boot.plymouth.theme = "stylix"`. While this module is enabled, its
`theme` owns that option, and the Stylix target stays off unless `theme` is
`"stylix"`. A Stylix host therefore gets the othrys theme by default, any
other theme it names, or the Stylix theme with `theme = "stylix"`. With this
module off, the Stylix target stays on as before.

The `eval-plymouth` check reads these cases back from evaluated hosts and
builds the theme package to confirm its script and every frame exist.

### Options

```nix
{{#include ../../../modules/system/plymouth.nix:plymouth-options}}
```
