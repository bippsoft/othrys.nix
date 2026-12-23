# CI/CD

GitHub Actions runs the flake's checks. The workflows live in
`.github/workflows/`.

## Pipeline

The **Build** workflow splits the flake's checks into two tiers. Both run on
every pull request, every push to `main` and every manual dispatch, so the core
tier reports early while the whole suite still gates what lands:

- **Commit signatures** (`signatures` job) verifies every commit of a push
  to `main`, and of a pull request from a branch of this repository, against
  the keys tracked under `keys/`. It is skipped for a pull request from a fork.
- **Core** (`core` job) runs on every PR/push/dispatch and builds its checks
  in one `nix build`. They are the lint hooks, the secret scan, the docs
  build, the host evaluations and read-backs in the table below, and
  `impermanence-test`. Their closures are small.
- **Core on ARM** (`core-aarch64` job) runs on every PR/push/dispatch on an
  `ubuntu-24.04-arm` runner. It builds the portable host evaluations for
  `aarch64-linux`, which is every check named in `portableChecks` in
  `flake/checks/default.nix`. It is not required by branch protection.
- **Core on darwin** (`core-darwin` job) runs on every PR/push/dispatch on a
  `macos-latest` runner, which is Apple Silicon. It builds the checks named in
  `darwinChecks` in `flake/checks/default.nix` apart from
  `darwin-enable-matrix`, which the Extended matrix builds on Linux, the
  `treefmt` check, every dev shell and the
  formatter for `aarch64-darwin`. Branch protection requires it.
- **Extended** (`extended` job) runs on every PR/push/dispatch. Neither the
  changed paths nor the pull request title decides whether it runs. A matrix fans the suite out, one runner per check:
  `eval-default` and the two desktop evals, `eval-ashell` (the bar's generated
  config for a desktop and a laptop), `enable-matrix` (every module
  enabled with defaults), and the runtime VM tests (`restic-test`,
  `headscale-test`, `auto-upgrade-test`, `crowdsec-test`, `router-test`, `router-ips-test`,
  `integration-test`, `listeners-test`, `impermanence-reboot-test`,
  `impermanence-wipe-test`, `wallpaper-test`, `keyring-test`, `soju-test`,
  `yubikey-onboard-dry-run`), and `darwin-enable-matrix` (every darwin module
  enabled with defaults). That last one evaluates aarch64-darwin hosts and
  builds none of them, so it runs on Linux and needs no macOS runner.
- **Extended verdict** (`extended-ok` job) turns the matrix into one status
  that branch protection can require. It passes only when every matrix leg
  succeeded, so a failed, cancelled or skipped leg fails it.

| Check | What it covers |
|-------|----------------|
| `pre-commit-check` | The eight commit hooks, run over the whole tree |
| `secret-scan` | gitleaks over every tracked file |
| `docs` | The MdBook build, with the generated options reference injected |
| `docs-includes` | Every include, anchor, relative link and heading fragment under `docs/src` resolves |
| `eval-host-min` | A minimal functioning host evaluates |
| `eval-host-headless`, `eval-host-server`, `eval-host-anonymous`, `eval-host-server-account` | The four server-contract host shapes, each with no Home Manager module imported |
| `eval-host-app-no-hm`, `eval-host-app-no-hm-full` | A slice of the app and desktop modules, and all of them, each on a host with an account that Home Manager does not manage |
| `eval-host-encrypted` | An encrypted workstation's disk shape, the disko layout with FIDO2 unlock beside impermanence, built to its top level so every assertion runs |
| `eval-pairs` | Every conflict or requirement between two modules or two options, each matched by a fragment of its assertion message |
| `eval-contract` | No module file takes `username` or `hostname`, only `modules/system/home.nix` writes `home-manager.users` on a NixOS or a darwin host, only `modules/system/impermanence.nix` writes `environment.persistence`, and the NixOS and darwin fixtures and the template pass `inputs` alone or nothing |
| `eval-inputs` | A host handed no `specialArgs` enables ashell, Hyprland, nixvim, comma and claude-code, gets each from this flake's lock, and gets the package it sets through a `package` option |
| `ci-coverage` | Every check of every system is named by a job in `build.yml` for that system, and every name there is a check |
| `eval-bootloader` | Every bootloader type with `secureBoot` off and on |
| `eval-host-hardening`, `eval-host-hardening-hibernate` | The hardening profile's values, and its hibernation assertion |
| `eval-impermanence` | What the impermanence module writes into the initrd |
| `eval-persistence` | What the app and desktop modules persist, with a managed account and without one |
| `eval-service-state` | What the service modules persist under impermanence |
| `eval-nix` | What the nix module trusts and pins |
| `eval-shell` | The login shell, the editor variables and the aliases |
| `eval-types` | The values the option types refuse, and the git identity and bridge or vlan reference assertions |
| `eval-exports` | The export list in `flake/modules.nix`, held to the module tree |
| `eval-optional-exports` | A host with `default` and no upstream module at all, a managed account rejected without `nixosModules.home`, an account Home Manager does not manage accepted without it, a host built from `nixosModules.full`, impermanence on a device named by hand, the rejection of impermanence without its export, and what the `disko`, `secrets` and `impermanence` exports write beside their upstream modules. The same for the darwin `default`, `stylix`, `secrets` and `full` exports, with a darwin host refused for want of `sops.age.keyFile` |
| `eval-template` | The `nix flake init` template, instantiated with only the inputs a consumer has, with no warning beyond the placeholder password hash and Home Manager's release-mismatch notice during a nixpkgs release bump |
| `eval-darwin-template` | The `darwin` template, instantiated the same way, with no warning beyond Home Manager's release-mismatch notice during a nixpkgs release bump, Lix as its Nix and Home Manager managing the user. The darwin job builds its toplevel |
| `eval-dev-shells` | The hooks each dev shell installs |
| `eval-darwin-host-min`, `eval-darwin-host-user`, `eval-darwin-host-apps`, `eval-darwin-host-full`, `eval-darwin-host-services`, `eval-darwin` | A darwin host from `darwinModules.default` with a user named, the same host with the system modules and Home Manager on, the same host with every darwin app on, a host from `darwinModules.full` with Stylix and the secrets plumbing on, one host each for SSH, Tailscale, mosh, the YubiKey and Ollama on by itself, and what the account, Nix, locale and service modules write there, the Ollama launchd agent's host and port, the T3 Code launchd agent, the senpai configuration and its refusal of an unset address, and the project-environment launchers that codex and Claude Code reach Home Manager and T3 Code through among them. The core job evaluates them with import-from-derivation off, and the darwin job builds the hosts. The app host takes a stand-in for the Paseo desktop app, since Hydra builds no `paseo.desktop` for aarch64-darwin and the runner would otherwise build the Electron app from source on every nixpkgs bump |
| `eval-auto-upgrade` | The evaluation-time rules of the auto-upgrade verify gate |
| `eval-ssh`, `eval-ssh-settings` | The known hosts and client defaults, the server's ports, firewall, jail and hardened defaults, and the mosh module's `programs.mosh` and UDP 60000 to 61000 with `openFirewall` on and off |
| `eval-pam` | Which PAM services take the YubiKey, and with what control |
| `eval-traefik` | The Traefik TLS floor, header defaults and TCP routers |
| `eval-soju` | soju's loopback listeners, message store, TLS credentials, firewall port and Traefik TCP router, the state directory it persists, the config it generates, and its five refusals |
| `eval-senpai` | What senpai hands Home Manager on NixOS, which is the address, the nickname, the `password-cmd` a password file sets and the further settings, the `senpai.scfg` rendered from them, the soju loopback default and its port, the cache directory it persists, the store path its type refuses, and its four refusals. `eval-darwin` reads the same on a Mac |
| `eval-router`, `eval-router-services` | The router's rendered ruleset, and the start-up defaults of Suricata and CrowdSec |
| `eval-headscale`, `eval-tailscale` | What the two modules render, pass to the daemon and refuse |
| `eval-exposure` | What ntfy, Scrutiny and the two Victoria stores expose and persist |
| `eval-grafana` | What the Grafana module serves and refuses |
| `eval-listen` | Where the metrics, logs, dashboard and alerting modules find each other |
| `eval-services` | What the smaller service modules pass upstream and refuse |
| `eval-k3s`, `eval-containers` | What k3s opens and requires, and what the container modules run and prune |
| `eval-gaming` | The `gamemode` group GameMode needs for its root helpers, the GameMode defaults and the GPU key for each vendor, the ntsync driver and device access with and without Steam, the ntsync rename, and osu!'s GameMode default and launcher |
| `eval-hardware`, `eval-nvidia` | What the hardware, CPU, mount and disk modules write, which NVIDIA driver a host gets, and the container toolkit on Podman and rootless Docker |
| `eval-desktop`, `eval-lock`, `eval-login` | What the desktop modules and terminals write, the session lock, and what greetd is handed |
| `eval-vicinae` | The Vicinae settings, theme, unit and persisted directories, the launcher chord on Hyprland and Niri with Vicinae on and off, and the hosts it writes nothing to |
| `eval-keyring` | The Secret Service provider each setting of `othrys.desktop.keyring` selects, the keyring written without a password, and the combinations the module refuses |
| `eval-theme` | The palette, fonts and schemes of `othrys.theme` on hosts with no Stylix module, and what the Stylix adapter hands over and takes back |
| `eval-wallpaper` | The wallpaper daemon's configuration for each form of `othrys.theme.wallpaper.source`, the hosts that get no daemon, and the image the Stylix adapter is handed |
| `eval-plymouth` | The theme, console log level, initrd verbosity and kernel parameters `othrys.system.plymouth` writes for each setting of `quiet` and `theme`, the single theme definition beside the Stylix adapter, and the theme package's script and frames |
| `eval-languages` | The binaries nixvim and VSCodium take from the language registry |
| `eval-floorp`, `eval-rustdesk` | The Floorp and Discord settings, and what RustDesk persists and launches |
| `eval-remmina` | Remmina's Home Manager service, the login service it leaves off unless a host turns it on, and the two directories it persists at 0700 |
| `eval-chromium` | Chromium's user package, wrapper arguments, extension manifests, persistence, registry guards and typed refusals |
| `eval-helium` | Helium's locked package, the launch arguments handed to its wrapper, the package and argument combinations it refuses, persistence and registry guards |
| `eval-claude-code` | The settings, pre-approved tools, skills and context the AI modules hand Claude Code |
| `eval-claude-desktop` | The package, the graphical and unfree refusals, what the module persists, and the local MCP servers its activation step merges into the app's config |
| `claude-desktop-activation` | The claude-desktop activation step, run against a config holding the app's own keys, no config, invalid JSON, whitespace and an unreadable file |
| `project-environment-launcher` | The launcher `othrys.apps.ai.projectEnvironment` puts in front of `codex` and `claude`, run around a stand-in program in a directory without an `.envrc`, with an allowed one, with a blocked one, in a git worktree whose `.envrc` matches the allowed main checkout and in one whose `.envrc` differs, in a worktree reached through a symlink, in a worktree the user denied, in one matching a main `.envrc` changed after it was allowed, under an environment direnv already loaded, and in a nested `.envrc` under a parent project's loaded environment, and with `trustWorktrees` off in a worktree whose `.envrc` matches the allowed main checkout. Each case reads `FOO`, the refusal line and the exit status back. The darwin job runs it too |
| `eval-orca` | The wrapped package and its telemetry switch, what the module persists, the graphical refusal, and the runtime port that opens on Tailscale's interface alone |
| `eval-t3code` | The agents T3 Code is handed, the telemetry and self-update switches of its wrappers, the server's systemd user unit and its command line for each listen mode, the firewall rule for `lan` and `tailscale`, what the module persists, and its five refusals |
| `eval-paseo` | The packages Paseo installs, the daemon's systemd user unit and lingering, the serve script's listen address, relay switch, web UI switch, hostnames, password and agent PATH for each setting, the direnv plugin's default and its config.json edit on and off with the switch entry that removes it, the unit's restart settings and PATH, the desktop package option, the firewall rule for `lan` and `tailscale`, what the module persists, its refusals and the warning for an open port without a password |
| `paseo-serve` | The Paseo serve script, run around a stand-in `paseo-server` with no `config.json`, with one the daemon wrote, with a stale plugin entry in the store and the plugin off, with an entry outside the store that stays, with an empty file and one jq cannot read, with a file that needs no change and is not rewritten, through the script a Home Manager switch runs with the plugin off, with a readable and a missing password file, and with the web UI on under two hostnames. Each case reads the file, its mode, the variables and umask the daemon is handed and the exit status back. The darwin job runs it too |
| `eval-codex` | The package, telemetry switches, sign-in store, skills, context and MCP servers the codex module hands Codex, and what it persists |
| `agent-config` | The committed Claude Code configuration under `.claude/`, which is the settings file, the hooks behind their dev-shell gate, the agent, skill and command frontmatter, and the hook program's refusals under pytest |
| `eval-gh` | The `gh` settings and credential helper, the wrapper a token file installs, and the read-only commands pre-approved for Claude Code |
| `yubikey-onboard-builds` | The onboarding script's package, whose build runs shellcheck and `bash -n` over the script |
| `impermanence-test` | A VM test of the wipe script and the persistence invariant |

**Core on ARM** (`core-aarch64` job) runs on the same events on an
`ubuntu-24.04-arm` runner. It builds the portable host evaluations for
`aarch64-linux`, which is every check named in `portableChecks` in
`flake/checks/default.nix`. It is not required by branch protection.

**Core on darwin** (`core-darwin` job) runs on the same events on a
`macos-latest` runner. `nixosSystem` cannot evaluate for a darwin system, so
`checks.aarch64-darwin` holds only the checks that evaluate no NixOS host.
They are the darwin hosts `eval-darwin-host-min`, `eval-darwin-host-user`,
`eval-darwin-host-apps`, `eval-darwin-host-full`, `eval-darwin-host-services` and `eval-darwin-template`, built there as systems, the read-back
`eval-darwin`, `pre-commit-check`, `secret-scan`, `docs-includes`,
`eval-dev-shells`, `agent-config`, `project-environment-launcher` and `paseo-serve`, and `darwin-enable-matrix`, which
the Extended matrix builds on Linux. The job also builds the `treefmt`
check, the eight dev shells and `formatter.aarch64-darwin`. Nix turns the
build sandbox off on macOS by default, and the job sets `sandbox = relaxed`, which sandboxes every build except one that asks for `__noChroot`, as the llm-agents build of Claude Code does on darwin. The job trusts `cache.numtide.com`, as a host with an llm-agents module does, so Claude Code, Codex and t3code arrive prebuilt. `cachix use` writes plain `substituters` and `trusted-public-keys` lines to the user `nix.conf`, which Nix reads after the system configuration, so a cache named only in `/etc/nix` is dropped. The job therefore appends the numtide cache and its key to the user `nix.conf` after the Cachix step, and a following step fails the job when `nix config show` lists either one missing. The
macOS runner has 3 CPUs, 7 GB of memory and 14 GB of disk, and it skips the
disk and swap steps of the Linux jobs. `yubikey-onboard` needs `unshare` and
`findmnt` and `options-doc` is rendered from a NixOS evaluation, so neither
package exists for darwin, and the `docs` and `yubikey-onboard-builds` checks
stay on Linux.

**Extended** (`extended` job) runs on every pull request, push and manual
dispatch. A matrix gives each check its own runner. The `extended-ok` job
reports one status for branch protection, and a failed, cancelled or skipped
matrix fails it.

| Check | What it covers |
|-------|----------------|
| `eval-default`, `eval-host-desktop`, `eval-host-desktop-niri` | The whole module tree with defaults, and the two desktop stacks |
| `eval-ashell` | The bar's generated config for a desktop and a laptop |
| `enable-matrix` | Every `othrys.*.enable` option turned on with defaults, where an expected failure has to carry the assertion message the allowlist names |
| `darwin-enable-matrix` | The same over every `othrys.*.enable` option of the darwin exports, the apps and desktop options over a managed account and the rest over a host with none, with Home Manager, Stylix and sops-nix imported, run on Linux by the Extended matrix |
| `restic-test` | A backup, a restore and the integrity check, in a VM |
| `headscale-test` | A Tailscale client registering against Headscale |
| `auto-upgrade-test` | The signature gate in front of the unattended upgrade |
| `crowdsec-test` | The CrowdSec engine and bouncer on a fresh host |
| `router-test`, `router-ips-test` | The router, Kea and Unbound on a virtual network, and Suricata inline on the NFQUEUE hook |
| `integration-test` | A booted machine with a representative set of modules |
| `listeners-test` | The listening sockets and the firewall accept rules of a booted server, compared with a list written in the test |
| `impermanence-reboot-test`, `impermanence-wipe-test` | Host identity across a reboot with an empty root, and the wipe unit booted from a btrfs root |
| `wallpaper-test` | The wallpaper daemon's unit, its rendered configuration and the directory built from a list of images, on a booted machine |
| `keyring-test` | A secret stored and read back through the Secret Service on two booted machines, one with a gnome-keyring store that has no password and one with `pass` and a software OpenPGP key |
| `soju-test` | soju started behind Traefik, an account made with `sojuctl`, registration in plaintext on loopback and over TLS through Traefik, the client address soju takes from the PROXY header, and a trusted peer that sends no header still registering |
| `yubikey-onboard-dry-run` | The packaged onboarding script's dry run as an unprivileged user, which must take the `unshare -Urm` path, exit 0, write nothing, and name a summary directory outside the working directory |

Unchanged derivations are pulled from the cache and not rebuilt.
On `x86_64-linux`, `nix flake check` runs every check regardless of tier.
On a Mac it runs the darwin list and `treefmt`. The Linux run includes
`comment-hygiene`, `contract-guards` and `treefmt` as checks of their own,
which no workflow job builds by name, since `pre-commit-check` runs all three
as hooks over the whole tree. On a Mac, `darwin-enable-matrix` is local only in the same way, since it
evaluates the same darwin hosts on any system and the Extended matrix builds
it on Linux.

The workflow lists its checks by name, so a check added to `flake/checks/`
and left out of `build.yml` would be built by no job. The `ci-coverage` check
fails on that. For each of `x86_64-linux`, `aarch64-linux` and
`aarch64-darwin` it reads the attribute names of `checks.<system>`, reads
`build.yml` for every `checks.<system>.<name>` installable and every item of
a `matrix.check` list whose build line names that system, and fails naming
any check that no job builds for its system and any listed name that is not
a check there. A matrix list with no build line naming a system fails too.
The four checks above are named in `localOnly` in
`flake/checks/ci-coverage.nix` for `x86_64-linux`, and `treefmt` for
`aarch64-linux`, which the treefmt-nix module registers on every system. An
entry there that a job does build, or that names no check, fails as well. A
new check therefore needs a line in `build.yml` or an entry in `localOnly`
with its reason.

Branch protection on `main` requires three statuses, `Core checks`,
`Core checks (darwin)` and `Extended verdict`.
That requirement is a repository setting, and the workflow only reports
them.

A newer push to a pull request cancels the run before it. A run on `main` is
never cancelled, since its concurrency group is keyed on the commit, so a
release commit keeps its run when another push follows it.

## Permissions

Every workflow starts from `permissions: contents: read`, and a job that needs
more declares it on itself. The `deploy` job of `pages.yml` holds `pages: write`
and `id-token: write`, while the `build` job beside it holds read access only.
The `analysis` job of `scorecard.yml` holds `security-events: write` and
`id-token: write`. The `update` job of `update-inputs.yml` holds
`contents: write` and `pull-requests: write`, which only its fallback uses.
It opens the pull request with a token minted from the maintenance GitHub App,
scoped to this repository with write on Contents and Pull requests, since a
pull request opened with `GITHUB_TOKEN` starts no workflow run. Every
`actions/checkout` step sets `persist-credentials: false`, so no job leaves the
token in `.git/config`. No job reads the pull request title or any other event
text.

## Workflows

| File | Jobs | Purpose |
|------|------|---------|
| `build.yml` | **core** | Every PR/push: lint, docs, `docs-includes`, `ci-coverage`, `eval-host-min`, the server-contract and app-contract evals, `eval-pairs`, `eval-contract`, `eval-inputs`, `eval-bootloader`, `impermanence-test` (fast gate) |
| `build.yml` | **core-aarch64** | Every PR/push: the portable host evaluations for `aarch64-linux` on an ARM runner |
| `build.yml` | **core-darwin** | Every PR/push: the darwin checks, dev shells and formatter for `aarch64-darwin` on a macOS runner |
| `build.yml` | **extended** | Every PR/push: a matrix of whole-tree evals, `enable-matrix`, `darwin-enable-matrix` and the runtime VM tests, one runner each |
| `build.yml` | **extended-ok** | Every PR/push: one status for the matrix, passing only when every leg succeeded |
| `pages.yml` | **build** + **deploy** | Builds this MdBook and publishes it to GitHub Pages on `main` (requires Pages enabled with Source = GitHub Actions) |
| `flake-inputs.yml` | **flake-inputs** | Health check of the nixpkgs pins in the flake lock, which covers the branch they track, their age and whether the release is supported. It runs when `flake.{lock,nix}` change and weekly, and it does not scan for security advisories |
| `update-inputs.yml` | **update** | Weekly `nix flake update`, opened as a `chore(flake)` pull request and never merged automatically. `nixpkgs` moves only as far as the newest commit that both `nixos-unstable` and `nixpkgs-unstable` have reached, so `core-darwin` finds its binaries on `cache.nixos.org` |
| `scorecard.yml` | **analysis** | OpenSSF Scorecard on `main`, weekly, and on branch protection changes. Publishes the score behind the README badge and uploads findings to code scanning |
| `codeql.yml` | **analyze** | Every PR, push to `main` and weekly: CodeQL with the `security-extended` queries over the workflows (`actions`) and the scripts under `flake/checks/` (`python`), one leg each, uploaded to code scanning. Nix has no CodeQL extractor and stays with statix, deadnix and gitleaks |

`.github/dependabot.yml` raises weekly PRs that move the sha pins of the actions
these workflows use. Nix inputs are left to `update-inputs.yml`.

## Disk Space

The `core` and `extended` jobs use [nothing-but-nix](https://github.com/wimpysworld/nothing-but-nix) to reclaim ~115GB of disk space on GitHub runners, replacing the default ~20GB limit.

On the `ubuntu-26.04` runners `/` and `/mnt` share one filesystem. The action
keeps a safe haven on `/` and gives every other free byte to `/nix`, at once
and then in the background while the job runs. The `extended` job replaces the
runner's swap with an 8G swapfile on `/` before the action runs, so the
swapfile is already used space when the action measures `/`. Allocated after
the action, the swapfile competed with that growth, and runners died with no
space left on `/` within seconds of starting. The job also raises
`root-safe-haven` to 10240MB, above the 6144MB that v12 resolves `auto` to for
`cleave`.

## Cachix

CI pushes to `othrys-nix.cachix.org`, which exists to make this repository's own
builds cheap. The expensive artifacts are the extended tier's VM tests, so a run
on `main` reuses closures a previous run already built.

It is not a distribution cache. Consuming flakes gain nothing from it, since this
repository builds a shell-script wrapper and a generated options reference while
a consumer's system closure comes from nixpkgs. Nothing here adds
`othrys-nix.cachix.org` to a host's substituters, and
`othrys.system.nix.cachix.*` exists so a consumer points at their own cache
instead.

Contributors can pull from it to skip rebuilding the VM tests locally:

```nix
nix.settings = {
  substituters = ["https://othrys-nix.cachix.org"];
  trusted-public-keys = [
    "othrys-nix.cachix.org-1:0CCqJPmhMxN3PLPDEoS+vChsmWgx1pQQ4Ih4qdfqbg4="
  ];
};
```

Runs on `main` push, and so do pull-request runs from `update_flake_lock_action`
on this repository. Every other pull-request branch reads without writing.
The workflow sets `skipPush` from one `CACHIX_SKIP_PUSH` value at the top of
`build.yml`. The bump branch is written by `update-inputs.yml` and changes only
`flake.lock`, while its runs build for hours since a nixpkgs move changes every
store path. Without the push, each rerun of a bump and the first run on `main`
after it landed repeated that build. A fork's run and a Dependabot run get no
Cachix token, so neither can push. The push filter drops source archives and man pages.
`extraPullNames` adds the `nix-community` and `hyprland` caches, so CI pulls
those prebuilt closures rather than rebuilding Hyprland from source, which is
what its deliberate refusal to follow `nixpkgs` would otherwise cost.

## Flake Checks

Defined in `flake/checks/`, with each VM test in its own file:

```nix
{{#include ../../../flake/checks/default.nix:checks}}
```

This repository holds no hosts, so host build checks belong to the consuming fleet flake.

## Documentation Includes

mdbook logs an include it cannot read, renders the page with nothing in its
place and exits 0. The `docs-includes` check is what fails instead. It runs
`flake/checks/docs-includes.py` over `docs/src`, which resolves each include
relative to the page that holds it and reports the page, the directive and the
reason when the file is missing, when the named anchor has no `ANCHOR:` and
`ANCHOR_END:` pair in the target, or when a line range starts past the end of
the file. The same pass reports a relative link to a page that does not exist
and a `#fragment` that matches no heading in the page it points at.

The `docs` check runs the resolver again before `mdbook build`, with the
generated options reference in place, so links into that page are resolved
there. The script needs only Python and runs from a checkout:

```bash
python3 flake/checks/docs-includes.py docs/src --generated reference/options.md
```

## Running Locally

```bash
just ci       # Full CI (lint plus flake check)
just lint     # Just linting
just check    # Just flake check
```
