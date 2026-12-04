{ dotnix, ... }: {
  dotnix.host.podman.nixos = { lib, ... }: {
    virtualisation.podman.enable = true;

    # NixOS otherwise starts both API sockets; the local CLI needs neither.
    systemd.sockets.podman.enable = lib.mkDefault false;
    systemd.user.sockets.podman.enable = lib.mkDefault false;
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

    homeManager = { lib, ... }: {
      services.podman = {
        enable = true;
        # Home Manager's timer also prunes images, so require explicit opt-in.
        autoUpdate.enable = lib.mkDefault false;
      };
    };

    homePersistence.home.persistence."/persist".directories = [ ".local/share/containers/storage" ];
  };
}
