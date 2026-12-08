{ inputs, ... }:
{
  dotnix.home.tuicr = {
    homeManager = { config, lib, pkgs, ... }:
      let
        tuicr = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.tuicr;
        toml = pkgs.formats.toml { };
        fullname = config.programs.git.settings.user.name or config.home.username;
      in
      {
        home.packages = [ tuicr ];

        xdg.configFile."tuicr/config.toml".source = toml.generate "tuicr.toml" {
          # Same palette as stylix and the tmux status line.
          theme = "catppuccin-mocha";

          # Helix parity: relative numbers and scrolloff 8; inline diffs
          # stay readable in the 90% popup.
          diff_view = "unified";
          relative_line_numbers = true;
          scroll_offset = 8;
          wrap = false;

          # Modal editing in the comment box — same muscle memory as helix.
          comment_vim = true;

          # `editor` is deliberately unset: it falls back to $EDITOR, which
          # programs.helix.defaultEditor already points at hx.

          # Nix owns the binary, so an update prompt can only ever be wrong.
          no_update_check = true;

          # Stamped on local comments; falls back from Git identity to home.username.
          username = fullname;

          comment_types = [
            { id = "issue"; definition = "must fix before merge"; color = "red"; }
            { id = "suggestion"; definition = "possible improvement"; color = "yellow"; }
            { id = "nit"; label = "nitpick"; definition = "small, optional"; color = "#d19a66"; }
            { id = "praise"; definition = "worth keeping"; color = "green"; }
          ];

          export.intro = "Review from a local tuicr session. Please address the comments below.";
        };

        programs.fish.shellAbbrs.cr = lib.getExe tuicr;
      };

    popup-launcher = { lib, pkgs, ... }:
      let
        tuicr = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.tuicr;
      in
      [{
        name = "tuicr";
        command = lib.getExe tuicr;
        width = "90%";
        height = "85%";
        key = "r";
        enable = _: true;
      }];
  };
}
