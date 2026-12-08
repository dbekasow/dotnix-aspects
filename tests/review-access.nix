{ source ? builtins.getFlake (toString ../.) }:
let
  inputs = source.inputs // { dotnix = source; self = source; };
  inherit (inputs.nixpkgs) lib;
  dotnix = source.denful.dotnix;
  system = "x86_64-linux";
  tuicr = inputs.llm-agents.packages.${system}.tuicr;
  fixture = { aliceIncludes ? [ ], bobIncludes ? [ ] }: {
    imports = [ (inputs.dotnix + "/modules/base") ];
    den.hosts.${system}.fixture.users = {
      alice.classes = [ "homeManager" ];
      bob.classes = [ "homeManager" ];
    };
    den.aspects.fixture = {
      nixos = {
        system.stateVersion = "25.11";
        nixpkgs.hostPlatform = system;
        home-manager.useGlobalPkgs = true;
        users.users = {
          alice = { isNormalUser = true; home = "/home/alice"; };
          bob = { isNormalUser = true; home = "/home/bob"; };
        };
      };
      provides = {
        alice = {
          includes = aliceIncludes;
          homeManager = {
            home.username = "alice";
            home.homeDirectory = "/home/alice";
            home.stateVersion = "25.11";
          };
        };
        bob = {
          includes = bobIncludes;
          homeManager = {
            home.username = "bob";
            home.homeDirectory = "/home/bob";
            home.stateVersion = "25.11";
          };
        };
      };
    };
  };
  evaluate = selections:
    (inputs.flake-parts.lib.mkFlake { inherit inputs; } (fixture selections)).nixosConfigurations.fixture.config;
  config = evaluate { aliceIncludes = [ dotnix.home.tuicr ]; };
  control = evaluate { };
  alice = config.home-manager.users.alice;
  bob = config.home-manager.users.bob;
  development = (evaluate { aliceIncludes = [ dotnix.home.development ]; }).home-manager.users.alice;
  tmux = evaluate {
    aliceIncludes = [ dotnix.home.tuicr dotnix.home.tmux ];
    bobIncludes = [ dotnix.home.tmux ];
  };
  tmuxAlice = tmux.home-manager.users.alice;
  tmuxBob = tmux.home-manager.users.bob;
  tmuxConfig = tmuxAlice.xdg.configFile."tmux/tmux.conf".text;
  tmuxTuicrEntry = ''"tuicr" r 'display-popup -EE -w 90% -h 85% -T " tuicr " -d "#{pane_current_path}" "${lib.getExe tuicr}"'';
  herdr = evaluate {
    aliceIncludes = [ dotnix.home.tuicr dotnix.home.herdr ];
    bobIncludes = [ dotnix.home.herdr ];
  };
  herdrAlice = herdr.home-manager.users.alice;
  herdrBob = herdr.home-manager.users.bob;
  herdrCommands = herdrAlice.programs.herdr.settings.keys.command;
  herdrMenu = lib.head (builtins.filter (binding: binding.key == "prefix+o") herdrCommands);
  bobHerdrMenu = lib.head (builtins.filter (binding: binding.key == "prefix+o") herdrBob.programs.herdr.settings.keys.command);
  assertions = {
    standaloneTuicrSelection =
      builtins.elem tuicr alice.home.packages
      && !(builtins.elem tuicr bob.home.packages)
      && alice.programs.fish.shellAbbrs.cr == lib.getExe tuicr
      && !(bob.programs.fish.shellAbbrs ? cr)
      && builtins.filter (package: package != tuicr) alice.home.packages == bob.home.packages
      && !alice.programs.tmux.enable
      && !alice.programs.herdr.enable
      && config.nixpkgs.overlays == control.nixpkgs.overlays
      && config.nix.settings.substituters == control.nix.settings.substituters
      && config.nix.settings.trusted-public-keys == control.nix.settings.trusted-public-keys;
    developmentSelectsTuicr =
      builtins.elem tuicr development.home.packages
      && development.programs.fish.shellAbbrs.cr == lib.getExe tuicr
      && development.xdg.configFile ? "tuicr/config.toml"
      && !(builtins.elem inputs.llm-agents.packages.${system}.hunk development.home.packages)
      && !(dotnix.home ? hunk);
    tmuxReviewMenu =
      builtins.elem tuicr tmuxAlice.home.packages
      && !(builtins.elem tuicr tmuxBob.home.packages)
      && tmuxAlice.programs.fish.shellAbbrs.cr == lib.getExe tuicr
      && lib.hasInfix ''bind -N "TUI popups" o display-menu'' tmuxConfig
      && lib.hasInfix (builtins.unsafeDiscardStringContext tmuxTuicrEntry) tmuxConfig
      && builtins.length (lib.splitString ''"tuicr" r'' tmuxConfig) == 2
      && !(lib.hasInfix "tuicr" tmuxBob.xdg.configFile."tmux/tmux.conf".text)
      && !(lib.hasInfix "-T prefix r display-popup" tmuxConfig)
      && lib.all (a: a.assertion) tmuxAlice.assertions
      && lib.all (a: a.assertion) tmuxBob.assertions;
    herdrReviewMenu =
      builtins.elem tuicr herdrAlice.home.packages
      && !(builtins.elem tuicr herdrBob.home.packages)
      && builtins.length (builtins.filter (binding: binding.key == "prefix+o") herdrCommands) == 1
      && !(builtins.any (binding: binding.key == "prefix+r") herdrCommands)
      && herdrMenu.type == "popup"
      && herdrMenu.width == "90%"
      && herdrMenu.height == "85%"
      && lib.hasInfix "echo 'r → tuicr'" herdrMenu.command
      && lib.hasInfix ("r) exec " + builtins.unsafeDiscardStringContext (lib.getExe tuicr) + " ;;") herdrMenu.command
      && builtins.length (lib.splitString "r) exec " herdrMenu.command) == 2
      && !(lib.hasInfix "tuicr" bobHerdrMenu.command)
      && lib.all (a: a.assertion) herdrAlice.assertions
      && lib.all (a: a.assertion) herdrBob.assertions;
  };
  failed = builtins.attrNames (lib.filterAttrs (_: passed: !passed) assertions);
in
if failed == [ ] then assertions
else throw "Review access fixture failed: ${lib.concatStringsSep ", " failed}"
