{ dotnix, ... }: {
  dotnix.host.podman.nixos = { lib, ... }: {
    virtualisation.podman.enable = true;

    # NixOS otherwise starts both API sockets. Keep the root API off; the
    # user socket is the rootless API surface
    systemd.sockets.podman.enable = lib.mkDefault false;
    systemd.user.sockets.podman.enable = lib.mkDefault true;
  };

  dotnix.account.podman.user = { lib, ... }: {
    # Rootless Podman needs subordinate IDs and a lingering user service,
    # like rootless Docker; the user manager must outlive the login session.
    # This does not grant group membership or additional privileges.
    autoSubUidGidRange = lib.mkDefault true;
    linger = lib.mkDefault true;
  };

  dotnix.home.podman = {
    includes = [ dotnix.account.podman ];

    homeManager = { lib, pkgs, ... }: {
      services.podman = {
        enable = true;
        # Home Manager's timer also prunes images, so require explicit opt-in.
        autoUpdate.enable = lib.mkDefault false;
      };

      home.packages = with pkgs; [
        podman-compose
        podman-tui
      ];
    };

    homePersistence.home.persistence."/persist".directories = [
      ".local/share/containers/storage"
    ];
  };
}
