# Dotnix-Aspects

A reusable library of [dendritic](https://github.com/mightyiam/dendritic) NixOS and Home Manager aspects built on Den. Consumers import its native Den namespace and activate features by including aspects in host and user compositions. Optional profiles are conveniences, not mandatory tiers.

## Feature catalog and discovery

Base and Desktop each keep their features and profiles in `features/` and `profiles/` under `modules/base/` and `modules/desktop/`, respectively. Small features can stay in one file; multi-part owners such as Helix, DMS, Niri, Firefox, and Tmux keep related parts and integrations local. Each module declares its public `dotnix.*` aspect names explicitly; filesystem names do not define public namespace paths.

Every role-scoped aspect lives in one of three uniform catalogs: `dotnix.host.*` for host behavior, `dotnix.home.*` for Home Manager behavior, and `dotnix.account.*` for account-level settings, so selections like `with dotnix.home; [ bat fd ripgrep ]` resolve uniformly. The top level stays reserved for cross-cutting aspects (`dotnix.popup-launchers`) and consumer-owned composites such as per-user aspects and hardware profiles; the library itself declares no other top-level aspects. Keep host and user selections separate, as in `host.dms`/`home.dms` and `host.noctalia`/`home.noctalia`. A home aspect can carry required settings for the same account, as `home.podman` does for subordinate IDs.

The source root's [`default.nix`](default.nix) lists the named public modules. Internally, Base and Desktop use import-tree to scan only their `features/` and `profiles/` directories; the group entry points are outside discovery. The pinned import-tree default selects `.nix` files and excludes paths containing relative `/_`. `default.nix` does not stop recursive scanning. This is a filename filter, not module-shape validation or a security boundary: explicitly supplied files bypass the filter, changing scan roots changes which paths are relative, and `initFilter` replaces the default predicate. Keep helpers outside discovery or under an owner-local `_private/` path and import them explicitly.

`modules/devtools/` owns repository tooling. The library's generated flake imports `modules/standalone/`, which assembles the groups, adds the consumer contract checks, and imports `modules/templates/` to publish the template. Consumers do not import the standalone entry point.

## Usage

Add the library as a source-only input and import named modules in your flake-parts configuration. Each Consumer owns one generated flake and lockfile, even if its hosts select different features. For a system-only VPS, import `system` to register the `host.server` profile, its underlying host features, and `account.users`. This does not register Home Manager or add it to the locked inputs.

```nix
# modules/parts.nix — system-only Consumer
{ inputs, ... }:
let
  modules = import inputs.dotnix;
in
{
  imports = [ modules.system ];

  flake-file.outputs = "dendritic";
  flake-file.inputs.dotnix = {
    url = "github:dbekasow/dotnix-aspects";
    flake = false;
  };
}
```

Before the first writer run in an existing Consumer, declare `dotnix` as source-only in both your `flake-file` configuration and the current generated `flake.nix`. Replace or remove every old `follows = "dotnix/..."` in both places, including `dotnix/home-manager`: point follows at Consumer-owned inputs, declare the inputs directly, or remove them if no longer needed. Make Den, flake-file, flake-parts, import-tree, and nixpkgs direct inputs. The template already has this bootstrap configuration. The imported groups declare their inputs via `flake-file`; regenerate with `nix run .#write-flake`, then run `nix flake lock`. The same two commands add or remove a group and its dependencies later.

For a system-only account, use the Den `user` class with `account.users`, set `user.openssh.authorizedKeys.keys` to the account's public keys, and select `host.server` on the host. Neither the host nor the account needs a managed vault or generated password. Supply the host's hardware and boot configuration separately, as well as any privilege escalation and recovery policy. See the [disposable VPS example](tests/consumer-generation/vps.nix).

For integrated Home Manager, import `modules.home` instead of `modules.system` (`home` includes `system`). For a headless Work consumer, add `modules.devtools` for repository tooling; neither import registers Desktop, YubiKey or managed vault features. WSL boot and mail authentication remain consumer choices. See the [Work fixture](tests/consumer-generation/myHost.nix) for a mail account with an existing credential command and independent Git settings.

To compose a host and integrated home, see the executable template at `modules/templates/dotnix/modules/hosts/myHost/configuration.nix` and `modules/templates/dotnix/modules/users/myUser/default.nix`:

```nix
{ dotnix, ... }:
{
  den.hosts.x86_64-linux.myHost.users.myuser.classes = [ "user" "homeManager" ];

  den.aspects.myHost = {
    provides.myuser.includes = [ dotnix.myuser ];
    includes = with dotnix.host; [ core boot-baseline network ];
    nixos.system.stateVersion = "26.11";
  };

  dotnix.myuser = {
    includes = with dotnix; [ account.users home.terminal ];
    homeManager.home.stateVersion = "26.11";
  };
}
```

The example omits hardware and disk configuration. With `devtools` imported, use `nix develop`, `nix fmt`, and `nix flake check`. The same import provides the vault commands `nix run .#generate` and `nix run .#rekey`. Select `managedSecrets` to register runtime vault features independently of those tools. Importing `desktop` once registers the graphical catalog and inputs for the consumer, not for every host's effective configuration. See the [migration example](docs/public-import-migration.md) for preserving a mixed consumer's selections.

Or start from the consumer template:

```console
nix flake new my-config -t github:dbekasow/dotnix-aspects
```

### Namespace and classes

The `system` import initializes Den and registers the `dotnix` namespace. The `home` import also provides custom persistence classes and declares the shared `popup-launcher` Quirk. Importing a group registers features; it does not activate them. Continue selecting features in Den aspects and entities. Selected Tmux and Herdr aspects share enabled launcher data only within the same user; each renders its own keys and runtime behavior.

## Composition rules

- **`host.core` includes Fish, Git with LFS, nix-ld, and nh** with its weekly cleanup and existing `NH_FLAKE` default for hosts with users. Fish is installed system-wide. Selecting `home.fish` or `home.nushell` directly also defaults the account's login shell to that shell; enable the matching shell on the host. The combined `home.shells` profile configures both without choosing a login shell. Use `account.fish`, `account.nushell`, or native `user.shell` to choose one independently. The minimal `host.server` profile does not inherit `host.core`.
- **Integrated homes get a baseline.** `host.home-manager` (included by `host.core`) supplies SSH and XDG defaults to its integrated homes. It does not provision accounts or select Age/Rekey. Select `home.core` directly for a standalone home that needs those defaults.
- **State history belongs to its owner.** Set `system.stateVersion` in each host and `home.stateVersion` for each HM user to their existing installed values; Den does not infer or advance them.
- **Host axis vs. user axis.** Consumers select aspects on `den.hosts.<system>.<host>` and user entities; Den's native output integration creates NixOS and Home Manager outputs.
- **Select the graphical foundation and compositor at the host.** `host.graphical` supplies the graphical foundation, including Stylix, to its integrated homes. `host.niri` supplies the Niri baseline there, including general window, workspace, and session bindings; selected app modules provide their own overridable launch bindings. `home.graphical` and `home.niri` remain available for standalone homes and do not enable host features.
- **Select one desktop shell per host.** Include `host.dms` or `host.noctalia` to give all of that host's integrated homes the same shell. Remove redundant `home.dms` or `home.noctalia` includes from those homes; a conflicting selection is an error. Standalone homes choose their own shell. Personal applications and the greeter remain independent. If you want a greeter, select at most one of `host.dms-greeter` and `host.noctalia-greeter`; both own greetd's default session.
- **Select applications and integrations independently.** Choose applications such as `home.ghostty`, `home.firefox`, and `home.thunderbird` individually, or use the optional `home.office` (onlyoffice, thunderbird) and `home.browsers` (firefox) domain bundles. Applications do not enable Niri; Stylix arrives with the graphical profiles, not with an application bundle. To add Firefox's Niri window rules, select `dotnix.home.firefox.niri` alongside `dotnix.home.firefox` and the Niri baseline. Select `dotnix.home.firefox.stylix` alongside Firefox and the graphical foundation for Firefox-specific Stylix targets. Firefox alone enables neither backend. Firefox add-ons prefer consumer `pkgs.nur` and otherwise use library-captured `inputs.nur.legacyPackages.${system}`, so no consumer NUR overlay is required.
- **Per-user Polkit agents.** Niri host support keeps Polkit authentication enabled but does not globally start an agent. The Niri home baseline starts Niri's agent for that user; DMS's Niri integration leaves that agent stopped for DMS users, whose DMS runtime provides its own agent. Users without DMS keep Niri's authentication agent.
- Registering an aspect does not activate it. Select `home.development` only for the chosen toolchain; it does not enable host trust/cache settings, Docker, nix-ld, or account shells. It carries Git, its aliases, and Tuicr review; Kubernetes is not part of it — select `dotnix.home.kubernetes` explicitly when wanted. Select `dotnix.home.tuicr` independently for review without the rest of development. Tuicr resolves from the locked numtide/llm-agents input, the same resolution `home.herdr` uses, and carries a managed `tuicr/config.toml` matching the rest of the review stack: the stylix palette, inline diffs with helix-style numbers, a modal comment box, and the issue/suggestion/nit/praise comment taxonomy. The Fish abbreviation `cr` runs the selected executable. In either Tmux or Herdr, Prefix `o`, then `r`, opens Tuicr in the shared popup menu only for homes selecting Tuicr. Selecting `home.tuicr` does not enable a multiplexer, an agent, or host cache/overlay settings. Hunk has been retired; existing occupant-created review data is not migrated or deleted. Prefix `w` opens Workmux's agents menu when Workmux and Tmux are both selected. The K9s popup follows `programs.k9s.enable`.
- Herdr is an explicit Tmux alternative: select `home.terminal-herdr` instead of `home.terminal` for a user who wants Herdr. The variant reuses `home.terminal` and excludes Tmux and Sesh; `home.terminal` and `home.term-ux` keep both for Tmux users. An explicit `home.workmux` beside `home.terminal-herdr` stays selected but does not satisfy Workmux's Tmux prerequisite. To use both multiplexers, compose `home.terminal` with `home.herdr` instead: the variant's Tmux and Sesh exclusions are authoritative. Selecting Herdr does not change any other user's composition.
- AI and agent-oriented choices are explicit: select `home.ai-tools` for skills and tokscale, `home.repomix` for repository packing, and `home.llm-agents` for the Pi `.pi` persistence contribution (this contribution does not install Pi; it requires the host and home persistence selections). `home.development`, `home.terminal`, and `home.term-ux` do not select Workmux. Select `home.workmux` separately: its intended workflow requires Tmux, which the consumer must also select; it does not enable Tmux or install its configured agent.
- `host.persistence` selects generic host persistence classes, routing, and NixOS `/persist` defaults without assuming a disk or boot layout; it works without Home Manager. Select `home.persistence` in a user's includes to apply the Home Manager `/persist` baseline only to that home. Select `host.btrfs-root-reset` separately for the existing `@root`/`@root-blank` Btrfs reset policy. Root reset neither selects generic persistence nor enables Disko; the consumer supplies a compatible machine layout.
- Persistence contribution audit one-liner: `grep -rn 'home.persistence' modules/base/features/ modules/desktop/features/`

## Reusable profiles

Profiles are optional, purpose-named combinations of reusable features for one selection scope — domain-oriented convenience bundles, not occupant archetypes and not a boot-baseline-to-workstation inheritance chain. Consumers can include individual aspects directly and make host system choices separately from user Home Manager choices. For example, a host may select `host.boot`, `host.network`, `host.disko`, `host.niri`, and `host.graphical`, while one user selects `home.ghostty`, `home.firefox`, `home.thunderbird`, and `home.terminal`. The inherited desktop foundation does not choose personal applications.

**Migrating desktop selections:** `host.desktop`, `home.desktop`, and `home.desktop-apps` are retired without aliases. Select `host.graphical` on the host (or `home.graphical` on a standalone home) and select the desired applications individually. To retain the former personal remainder, explicitly choose the wanted `home.alacritty`, `home.ghostty`, `home.anki`, and `home.handy` features. Remove duplicate app launch bindings to inherit the defaults, or keep native bindings as overrides.

The profile inventory, with each profile's purpose:

| Profile                                                              | Roles      | Purpose                                                                              |
| -------------------------------------------------------------------- | ---------- | ------------------------------------------------------------------------------------ |
| `boot-baseline`                                                      | host       | Shared boot and journald behavior without choosing a bootloader or disk layout.      |
| `core`                                                               | host, home | Universal baseline for its role; standalone and overrides nothing.                   |
| `shells`                                                             | home       | Fish and Nushell without choosing a login shell.                                     |
| `graphical`                                                          | host, home | Graphical foundation including Stylix; compositor support and greeter stay explicit. |
| `office`                                                             | home       | Office suite and the GUI mail client: onlyoffice, thunderbird.                       |
| `browsers`                                                           | home       | Browser suite: firefox.                                                              |
| `terminal`                                                           | home       | Composition of the `term-*` sub-bundles.                                             |
| `terminal-herdr`                                                     | home       | `terminal` with Herdr instead of the multiplexers, via `excludes`.                   |
| `development`                                                        | home       | Editor, VCS, automation, and Tuicr review, including Git and jj.                     |
| `mail`                                                               | home       | Terminal mail: aerc, maildir.                                                        |
| `server`                                                             | host       | Headless baseline: boot-baseline, ssh, security.                                     |
| `workstation`                                                        | host       | Boot baseline, Bluetooth, network/Wi-Fi, PipeWire, and general power services.       |
| `term-cli`, `term-monitoring`, `term-nix`, `term-secrets`, `term-ux` | home       | Occupant-granular terminal building blocks, selectable without `terminal`.           |

`excludes` is the variant and subtraction mechanism: authoritative and subtree-scoped, it removes members that arrive transitively through `includes`; another include in the same user scope does not defeat those exclusions. `home.terminal-herdr` is the worked example: `{ includes = [ terminal herdr ]; excludes = [ tmux sesh ]; }`. Profile modules use freeform nested keys — includes-only bundles without `meta` or constraints; a `provides` nested key is the documented upgrade path if a profile ever needs them.

## Host and user composition

Compose host system functions and personal Home Manager choices independently:

| Selection scope   | Typical includes                                                                                                            | Ownership                                                                                                       |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Host entity       | `host.core`, `host.workstation`, `host.server`, `host.graphical`, `host.niri`, `host.dms-greeter`, `host.noctalia-greeter`  | Consumer chooses system behavior and hardware; disk path, secrets, and `system.stateVersion` remain host-owned. |
| Account selection | `account.users`                                                                                                             | Consumer selects account foundation per named user; `account.passwords` is separate and opt-in.                 |
| Home selection    | `home.core`, `home.graphical`, `home.firefox`, `home.development`, `home.mail`, `home.terminal`, `home.office`, `home.niri` | Consumer chooses personal Home Manager features and `home.stateVersion`; integrated Home Manager is optional.   |

`host.core` includes `host.home-manager`, which routes the SSH and XDG baseline. With the named imports, integrated homes no longer need their own `home.core` selection. Keep explicit Age/Rekey selections if they are in use. `host.workstation` combines `host.boot-baseline`, `host.bluetooth`, `host.network`, `host.network-wifi`, `host.pipewire`, and `host.power`; all remain individually selectable. It does not choose a bootloader, Disko layout, persistence, root reset, performance tuning, geolocation, or YubiKey support. Select those independently for the machine when wanted. `host.server` provides only its intentionally small reusable behavior. `host.disko` supplies reusable geometry but no device default: every host importing it must set native `disko.devices.disk.main.device` to its own disk path. The consumer contract checks below verify the server remains independent of workstation tuning and disk configuration.

`host.power` enables Upower, power-profiles-daemon, and the existing CPU power diagnostic tool without choosing thermal, sleep, resume, key/lid, or battery policy. **Migration:** the previous workstation/power composition's custom hibernation recipe is not preserved automatically. A host that needs it must explicitly provide its own native `boot.resumeDevice`, any appropriate swapfile resume offset and kernel sleep mode, and the desired `systemd.sleep.settings.Sleep`, `services.logind.settings.Login`, and `services.upower` policy. Check the actual device, swapfile offset, hardware sleep capabilities, and supported hibernation behavior on that machine; do not copy another host's values blindly. Select or configure thermald separately if appropriate for the hardware.

For rootless Docker, select `dotnix.host.docker` for the NixOS daemon and rootless capability and `dotnix.home.docker` for the desired user. The home aspect adds LazyDocker and Dive and includes `dotnix.account.docker` (subordinate IDs and linger) and `dotnix.home.docker-persistence` (the `.local/share/docker` directory when persistence routing is enabled). Linger lets the user's services keep running after logout. No Docker group membership is added. The account and persistence aspects can also be selected separately.

For rootless Podman, select `dotnix.host.podman` for NixOS `virtualisation.podman` and `dotnix.home.podman` for the desired user. The home aspect enables Home Manager `services.podman`, ships `podman-compose` (which also backs the `podman compose` subcommand), includes subordinate UID/GID allocation for the same account, and preserves the default rootless storage directory when persistence routing is enabled. A separate `dotnix.account.podman` selection is only needed for accounts that do not select `home.podman`. No API socket, Docker alias, automatic image update or prune, extra group, or linger is enabled. Bind-mounted application data is a separate persistence choice.

`dotnix.home.development` includes Jujutsu by default. To add it without the rest of the profile, select `dotnix.home.jj`. When the home has a Git author name and email, jj inherits them as defaults. jj uses the configured Helix package as its default editor. Override `programs.jujutsu.settings.user` or `programs.jujutsu.settings.ui.editor` for a different author or editor. The aspect does not enable Git or Helix or convert existing repositories.

Persistence follows the same scope separation: selected `systemPersistence` contributions route to the host's OS class, while selected `homePersistence` contributions route only to the relevant user's Home Manager class. `host.persistence` activates these routing policies and the NixOS `/persist` baseline; select `home.persistence` separately in each intended user's includes for that home's Home Manager baseline. Neither class registration nor `host.btrfs-root-reset` activates generic persistence. The root-reset policy adds only the Btrfs rollback service and initrd support; it does not enable Disko or generic persistence. For PipeWire, select `pipewire` on the host for audio services and in the intended user's scope for `.local/state/wireplumber`; do not import the entire host aspect tree into that user's home. Unselected features and unrelated users receive no contribution. Excluding the routing policies leaves the explicitly selected Persistence baselines available without routing feature contributions.

`home.mail` is an opt-in bundle; include it only for users who read mail. Select `host.dms` or `host.noctalia` for a shared graphical shell. Choose a greeter separately if needed. New bundles should appear with their first real consumer, not from theory.

Git defaults to the primary mail account's name and address; rbw defaults to its address. These defaults follow primary mail changes. Override `programs.git.settings.user.name`, `.email`, or `programs.rbw.settings.email` for separate identities. Without a primary mail account, no defaults are inferred; set the rbw email explicitly when selecting it. When selecting `maildir`, set `programs.notmuch.settings.user.name` and `programs.notmuch.settings.user.primary_email` through their native options.

## Channel choice

The Consumer owns its direct `nixpkgs` input. Override `flake-file.inputs.nixpkgs.url` in your Consumer to change the default channel; library dependency declarations follow this root input where supported. The source-only `dotnix` input has no dependency graph to follow through.

After updating the library, refresh only that source with `nix flake update dotnix`. If it changes the groups' input declarations, regenerate and lock the flake as above. To try a local checkout without changing a portable lock, use `--no-write-lock-file --override-input dotnix git+file:///path/to/dotnix-aspects`.

## Secrets and authentication (conventional resources)

Secret identities, vault files, certificates and YubiKey mappings belong to the consumer repository. Host and home behavior are selected separately; the library wires resources from the conventional layout below, and every wiring is a `mkDefault` — consumers deviate by setting the native options:

| Resource                   | Conventional location                                   |
| -------------------------- | ------------------------------------------------------- |
| Host CAs                   | `modules/hosts/<host>/certificates/*.crt`               |
| Host secret sources        | `modules/hosts/<host>/secrets/`                         |
| Host generated/local rekey | `modules/hosts/<host>/secrets/{generated,local}/`       |
| Host rekey public key      | `modules/hosts/<host>/secrets/ssh_host_ed25519_key.pub` |
| Home secret sources        | `modules/users/<user>/secrets/`                         |
| Home generated/local rekey | `modules/users/<user>/secrets/{generated,local}/`       |
| Home rekey public key      | `modules/users/<user>/secrets/home-key.pub`             |

Greeters are host-wide and do not inspect account ordering, Home Manager selections, or user shells. For DMS, provide consumer-owned configuration homes and optional files through native `programs.dms-greeter.configHome` and `programs.dms-greeter.configFiles`. For Noctalia, provide consumer settings and assets through native `services.displayManager.noctalia-greeter.settings`, including direct wallpaper paths when needed. Selecting either host greeter leaves user homes unchanged; see the consumer template's greeter resource example.

| Capability                  | Selection                                                         |
| --------------------------- | ----------------------------------------------------------------- |
| Agenix host support         | `dotnix.host.age`                                                 |
| Agenix Home Manager support | `dotnix.home.age`                                                 |
| Host/home agenix-rekey      | `dotnix.host.age-rekey`, `dotnix.home.age-rekey`                  |
| System certificates         | `dotnix.host.certificates` (collects the host CA directory above) |
| OpenSSH server/client       | `dotnix.host.ssh`, `dotnix.home.ssh`                              |
| Tailscale host service      | `dotnix.host.tailscale` (opt-in via `modules.server`)             |
| GnuPG and GPG Agent         | `dotnix.host.gnupg`, `dotnix.home.gpg-agent`                      |
| RBW                         | `dotnix.home.rbw`                                                 |
| YubiKey hardware and PAM    | `dotnix.host.yubikey`, `dotnix.host.yubikey-pam`                  |

Import `modules.server` alongside `modules.system` or `modules.home`; it does not activate any services by itself. For declarative Tailscale enrollment, configure the host's Age secret as `age.secrets.tailscale-auth-key`. The aspect defaults `services.tailscale.authKeyFile` to that secret's decrypted runtime path and leaves it unset if there is no such secret. The Consumer owns the encrypted file, tailnet access policy, and firewall rules. Select `host.persistence` from `modules.home` separately to persist Tailscale state under `/persist`.

Host and home `age.rekey` resources stay independently selectable, and native home rekey does not require host-side age-rekey. For a host-provisioned identity selected on a specific host and account, use [`dotnix.home.managed-secrets`](docs/managed-home-secrets.md). Overriding the native `secretsDir` relocates `generated/` and `local/` for the native selections. `masterIdentities` and `extraEncryptionPubkeys` remain consumer-owned and explicit.

```nix
# Consumer host module — identities stay explicit; resource paths come
# from the conventional layout above unless overridden natively:
age.rekey.masterIdentities = [ ./masterkey.age ];
security.pam.u2f.settings.authfile = ./secrets/u2f-mappings;
```

`dotnix.account.passwords` remains a separate per-account opt-in. It creates generated password secrets only when host rekey resources yield a host public key (explicit or from the conventional layout); otherwise users remain mutable. YubiKey-PAM does not require agenix-rekey or desktop support. Its authfile is supplied through `security.pam.u2f.settings.authfile` or the NixOS PAM default. DMS uses the native U2F authfile only when one is configured.

With Desktop imported, select `dotnix.host.pavucontrol` for the graphical audio mixer or `dotnix.host.yubioath-flutter` for Yubico Authenticator on the hosts that need them. Neither is selected by a profile. `host.pipewire` still provides audio, and `host.yubikey-pam` still provides PAM U2F and the YubiKey CLI.

GUI pinentry integrations are separately selectable as `dotnix.home.gpg-agent-gui` and `dotnix.home.rbw-gui`. `home.graphical` does not select or override them; consumer module definitions can still override their native pinentry options.

## Theming

DMS/matugen is the single source of truth for the shell and its ~20 matugen template targets (bar, niri, GTK, Firefox, Qt5ct/Qt6ct, terminals …), recolored from the wallpaper palette. Stylix covers the targets matugen does not (GTK apps, Firefox, icons, cursors, fonts) and owns all NixOS `qt.*` options — its plain assignments always override `mkDefault`, which is why the former `qt-theme` aspect was removed as redundant. `dms-settings.nix` holds only real deltas against the pinned DMS rev; DMS itself manages schema defaults and `configVersion`. Keep per-app theme overrides out of aspects unless matugen/stylix provably cannot cover them.

Stylix is part of the `graphical` profiles on both roles; explicit `dotnix.host.stylix`/`dotnix.home.stylix` selections remain for hosts and homes that want theming without the rest of the graphical foundation. Set consumer wallpapers through native NixOS or Home Manager `stylix.image` options; the feature does not infer an image from consumer repository paths. Theme and font defaults remain overridable through native Stylix options.

**Noctalia** is a second palette authority: it generates its own wallpaper-based palettes and must not double-theme apps — keep its built-in app templates off and let stylix own app themes. When the matugen bridge is wanted, feed matugen's output through `programs.noctalia.customPalettes` (`theme.source = "custom"`).

Override the right bar widget list with `programs.noctalia.settings.bar.default.end`. To replace the entire `settings` value with raw TOML or a TOML file, use `lib.mkForce`; this also replaces any Stylix settings in that value.

## Consumer contract checks

Run `nix fmt` and `nix flake check --no-write-lock-file --accept-flake-config` before submitting changes. The regular check evaluates the headless composition, headless security, Niri/DMS, terminal composition, and review-access consumer contracts through the import groups and their final NixOS or Home Manager outputs. It also builds their check derivations alongside the existing formatter, generated-flake consistency, and pre-commit checks. The behavioral contracts are evaluated by Nix; building their marker derivations does not activate a system or prove runtime behavior.

Extend the focused fixtures in `tests/` when changing a related consumer contract, or register a similarly focused fixture in `modules/standalone/consumer-checks.nix` so it runs with the same gate. The headless, Niri/DMS, terminal composition, and review-access fixtures accept the library flake as an argument for pure flake evaluation; for a direct run against the checkout, use:

```console
nix eval --impure --raw --file tests/headless-composition.nix --apply 'fixture: fixture { }'
nix eval --impure --json --file tests/niri-dms.nix --apply 'fixture: fixture { }'
nix eval --impure --json --file tests/terminal-composition.nix --apply 'fixture: fixture { }'
nix eval --impure --json --file tests/review-access.nix --apply 'fixture: fixture { }'
bash tests/niri-dms-conflict.sh
```

The last command separately exercises the diagnostic on a conflicting system evaluation. Run `bash tests/consumer-generation.sh --system-only` to generate and lock a disposable system-only Consumer and evaluate its SSH account, module catalog, and lock graph. The separate consumer-template build and VM checks are not part of these evaluation-only contracts.

## Key Design Decisions

**Dendritic pattern** — Each file owns its feature across all configuration classes. Values are shared via `let`-bindings or flake-parts options, not `specialArgs`.

**Secrets with agenix-rekey** — Host and home secrets use separate `dotnix.host.age-rekey` and `dotnix.home.age-rekey` selections. Consumers provide their native `age.rekey` resource options; the library supplies no repository path defaults. `dotnix.account.passwords` remains a separate per-account opt-in and requires explicit host rekey resources.

**Den-native outputs** — The system import registers `dotnix` through `den.namespace`, and the Consumer evaluates its own Den host and user entities. This library defines reusable aspects and profiles; it does not build hosts or inject profiles.

## License

MIT
