{ self, ... }:
{
  # Pi-hole on every host that imports this module. Exactly one host is the
  # primary: it serves DHCP and the web UI. The others answer DNS only, so the
  # LAN and the tailnet keep resolving when the primary is down.
  flake.modules.nixos.pihole =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      cfg = config.fb.pihole;
      inherit (config.fb.host) hostName;

      # NixOS hosts of this flake, with Pi-hole primaries first
      nixosHosts = lib.filter (c: c.options ? fb && c.options.fb ? host) (
        lib.attrValues self.nixosConfigurations
      );
      piholeHosts = lib.sortOn (c: if c.config.fb.pihole.primary then 0 else 1) (
        lib.filter (c: c.options.fb ? pihole && c.config.services.pihole-ftl.enable) nixosHosts
      );
      primaries = lib.filter (c: c.config.fb.pihole.primary) piholeHosts;
      primaryIp = (lib.head primaries).config.fb.host.ip;
      piholeIps = map (c: c.config.fb.host.ip) piholeHosts;

      # Static-IP hosts aren't registered by DHCP. Pi-hole already answers its own host name.
      otherHosts = lib.filter (c: c.config.fb.host.hostName != hostName) nixosHosts;
      hostRecords = lib.concatMap (c: [
        "${c.config.fb.host.ip} ${c.config.fb.host.hostName}.lan"
        "${c.config.fb.host.ip} ${c.config.fb.host.hostName}"
      ]) otherHosts;
    in
    {
      options.fb.pihole.primary = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Serve DHCP and the web UI from this host's Pi-hole (exactly one host).";
      };

      config = {
        assertions = [
          {
            assertion = lib.length primaries == 1;
            message = "Exactly one host must set fb.pihole.primary.";
          }
        ];

        # Upstream creates gravity.db only in pihole-ftl-setup, which runs only when
        # `lists` is non-empty. Without it FTL logs an error every second.
        systemd.services.pihole-ftl-gravity-init =
          let
            ftl = config.services.pihole-ftl;
          in
          {
            description = "Create Pi-hole's gravity database if missing";
            after = [ "pihole-ftl.service" ];
            wantedBy = [ "pihole-ftl.service" ];
            unitConfig.ConditionPathExists = "!${ftl.settings.files.gravity}";
            serviceConfig = {
              Type = "oneshot";
              User = ftl.user;
              Group = ftl.group;
              ReadWritePaths = [
                ftl.configDirectory
                ftl.stateDirectory
                ftl.logDirectory
              ];
            };
            script = ''
              ${lib.getExe ftl.piholePackage} -g
              # make FTL reopen the new database
              ${lib.getExe' pkgs.procps "kill"} -s SIGRTMIN "$(${lib.getExe' pkgs.systemd "systemctl"} show --property MainPID --value pihole-ftl.service)"
            '';
          };

        services.pihole-web = lib.mkIf cfg.primary {
          enable = true;
          ports = [ 168 ];
          # Pi-hole FTL >= 6.9 answers 403 to UI requests whose Host header isn't webserver.domain.
          hostName = "pihole.fbozzo.dpdns.org";
        };

        services.pihole-ftl = {
          enable = true;
          package = pkgs.pihole-ftl;
          openFirewallDNS = true;
          openFirewallDHCP = cfg.primary;
          privacyLevel = 0; # full visibility. Up to 3
          queryLogDeleter = {
            enable = true;
            age = 120; # days
          };
          lists = [
            # {
            #   url = "https://easylist.to/easylist/easylist.txt";
            #   type = "block";
            #   enabled = true;
            #   description = "EasyList";
            # }
            # {
            #   url = "https://easylist.to/easylist/easyprivacy.txt";
            #   type = "block";
            #   enabled = true;
            #   description = "EasyPrivacy";
            # }
            # {
            #   url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
            #   type = "block";
            #   enabled = true;
            #   description = "Steven Black Hosts";
            # }
          ];
          settings = {
            dns = {
              listeningMode = "ALL";
              upstreams = [
                "8.8.8.8" # Google
                "2001:4860:4860::8888"
                "1.1.1.1" # Cloudflare
                "2606:4700:4700::1111"
                "9.9.9.11" # Quad9
                "2620:fe::11"
              ];
              hosts = [
                # split horizon dns with dnsmasq's localise-queries directive
                # https://discourse.pi-hole.net/t/pi-hole-tailscale-and-split-horizon/74407/9
                # TODO: split horizon dns with iOS hotspot tethering
                # https://github.com/tailscale/tailscale/issues/15352
                "192.168.1.89 fbozzo.dpdns.org"
                "100.76.213.79 fbozzo.dpdns.org"
              ]
              ++ hostRecords
              ++ (builtins.concatLists (
                map (service: [
                  "192.168.1.89 ${service.subdomain}.fbozzo.dpdns.org"
                  "100.76.213.79 ${service.subdomain}.fbozzo.dpdns.org"
                ]) config.fb.exposedServices
              ));
              # DHCP leases (the "lan" domain) live on the primary: ask it for those names.
              revServers = lib.optional (!cfg.primary) "true,192.168.1.0/24,${primaryIp},lan";
            };
            misc.dnsmasq_lines =
              # Hand out every Pi-hole as DNS server, primary first, so clients fail over.
              lib.optional cfg.primary "dhcp-option=option:dns-server,${lib.concatStringsSep "," piholeIps}"
              # Answer the flake's hosts locally instead of forwarding them to the primary
              # with the rest of "lan": with the primary down, their AAAA queries would time out.
              ++ lib.optionals (!cfg.primary) (
                lib.concatMap (c: [
                  "local=/${c.config.fb.host.hostName}.lan/"
                  "local=/${c.config.fb.host.hostName}/"
                ]) nixosHosts
              );
            dhcp = {
              active = cfg.primary;
              start = "192.168.1.100";
              end = "192.168.1.250";
              router = "192.168.1.254";
              leaseTime = "24h"; # default 1h: clients would lose their address soon after the primary goes down
              ipv6 = true;
              logging = true;
              ignoreUnknownClients = false;
              hosts = [ ];
            };
          };
        };

        fb.services = lib.optionals cfg.primary [
          {
            name = "pihole";
            port = builtins.fromJSON config.services.pihole-web.ports;
            gatusHealthcheckEndpoint = "/api/stats/summary";
            category = "infrastructure";
            icon = "di:pi-hole";
            auth.mode = lib.mkIf config.fb.authelia.enable "forwardAuth";
            extraGatusConditions = [
              "[BODY].queries.total > 0"
              "[BODY].gravity.domains_being_blocked > 0"
            ];
            toBackup = [
              # config.services.pihole-ftl.stateDirectory # ~170MiB daily
            ];
          }
        ];
      };
    };
}
