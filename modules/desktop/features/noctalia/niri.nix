{ lib, ... }:
{
  dotnix.home.noctalia.homeManager =
    { config, options, ... }:
    {
      config = lib.optionalAttrs (options.programs ? niri && options.programs.niri ? settings) {
        programs.niri.settings =
          let
            inherit (config.lib.niri.actions) spawn;
            lockedMediaBind = command: {
              allow-when-locked = true;
              action = spawn "noctalia" "msg" command;
            };
          in
          {
            binds = {
              "Mod+Space".action = spawn "noctalia" "msg" "panel-toggle" "launcher";
              "Mod+S".action = spawn "noctalia" "msg" "panel-toggle" "control-center";
              "Mod+N".action = spawn "noctalia" "msg" "panel-toggle" "control-center" "notifications";
              "Mod+Comma".action = spawn "noctalia" "msg" "settings-toggle";
              "Mod+X".action = spawn "noctalia" "msg" "panel-toggle" "session";
              "Mod+V".action = spawn "noctalia" "msg" "panel-toggle" "clipboard";
              "Mod+Alt+N".action = spawn "noctalia" "msg" "nightlight-force-toggle";
              "Super+Alt+L".action = spawn "noctalia" "msg" "session" "lock";
              "Alt+Tab" = {
                repeat = false;
                action = spawn "noctalia" "msg" "window-switcher" "hold";
              };
              "XF86AudioRaiseVolume" = lockedMediaBind "volume-up";
              "XF86AudioLowerVolume" = lockedMediaBind "volume-down";
              "XF86AudioMute" = lockedMediaBind "volume-mute";
              "XF86AudioMicMute" = lockedMediaBind "mic-mute";
              "XF86MonBrightnessUp" = lockedMediaBind "brightness-up";
              "XF86MonBrightnessDown" = lockedMediaBind "brightness-down";
            };

            # Notification actions and window activation from Noctalia carry an
            # XDG activation serial niri would otherwise reject.
            debug.honor-xdg-activation-with-invalid-serial = [ ];

            layer-rules = [
              # Place Noctalia's blurred wallpaper backdrop in niri's overview;
              # pairs with [backdrop].enabled in the shell aspect.
              {
                matches = [{ namespace = "^noctalia-backdrop"; }];
                place-within-backdrop = true;
              }
              # Noctalia publishes blur regions for bar, panels, dock, OSD and
              # notifications itself; only the switcher needs an explicit rule.
              {
                matches = [{ namespace = "noctalia-window-switcher"; }];
                background-effect = {
                  blur = true;
                  xray = false;
                };
              }
            ];

            window-rules = [
              {
                matches = [{ app-id = "dev.noctalia.Noctalia"; }];
                open-floating = true;
                default-column-width.fixed = 1080;
                default-window-height.fixed = 920;
              }
            ];
          };
      };
    };
}
