{ self, ... }:
{
  # Services published under *.fbozzo.dpdns.org. Every host declares its own in
  # `fb.services`; the gateway (the host running traefik, i.e. neos) publishes
  # `fb.exposedServices`: its own, plus those of every other host, reached over
  # the tailnet at that host's fb.host.tailnetFqdn.
  flake.modules.nixos.fb-services =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    with lib;
    let
      serviceModule = types.submodule (
        { config, ... }: {
          options = {
            name = mkOption { type = types.str; };
            subdomain = mkOption {
              type = types.nullOr types.str;
              default = config.name;
            };
            port = mkOption { type = types.int; };
            gatusHealthcheckEndpoint = mkOption {
              type = types.nullOr types.str;
              default = null;
            };
            category = mkOption {
              type = (
                types.enum [
                  "ai"
                  "media"
                  "infrastructure"
                  "observability"
                  "misc"
                ]
              );
            };
            icon = mkOption { type = types.str; };
            auth = {
              mode = mkOption {
                type = types.enum [
                  "none"
                  "oidc"
                  "forwardAuth"
                ];
                default = "none";
              };
              oidcClient = mkOption {
                type = types.nullOr (pkgs.formats.yaml { }).type;
                default = null;
                description = "Authelia OIDC client configuration, owned by the service.";
              };
              forwardAuthHeaders = mkOption {
                type = types.listOf types.str;
                default = [ ];
                description = "Identity response headers to copy from Authelia to this service.";
              };
            };
            extraGatusConditions = mkOption {
              type = types.listOf types.str;
              default = [ ];
            };
            toBackup = mkOption {
              type = types.listOf types.str;
              default = [ ];
            };
            backupPrepareCommand = mkOption {
              type = types.lines;
              default = "";
              description = "Commands to prepare this service's files before the shared backup.";
            };
          };
        }
      );

      # distinct values that appear more than once, in first-occurrence order
      dupes = xs: unique (filter (x: count (y: y == x) xs > 1) xs);

      services = config.fb.services;
      exposed = config.fb.exposedServices;
      isGateway = config.services.traefik.enable;
      dupeNames = dupes (map (s: s.name) exposed);
      dupeSubdomains = dupes (map (s: s.subdomain) exposed);
      dupePorts = dupes (map (s: s.port) services);

      # Other hosts' services, addressed by their tailnet name.
      remoteServices = concatMap (
        c:
        map (s: s // { address = c.config.fb.host.tailnetFqdn; }) c.config.fb.services
      ) (
        attrValues (
          filterAttrs (
            _: c:
            c.options ? fb
            && c.options.fb ? services
            && c.config.fb.host.hostName != config.fb.host.hostName
          ) self.nixosConfigurations
        )
      );
    in
    {
      options.fb = {
        services = mkOption {
          type = types.listOf serviceModule;
          default = [ ];
          description = "Services of this host to publish through the gateway.";
        };
        exposedServices = mkOption {
          type = types.listOf types.raw;
          readOnly = true;
          default = map (s: s // { address = "localhost"; }) services ++ remoteServices;
          description = ''
            Services the gateway publishes: this host's and every other host's, each with
            `address`, the host the gateway reaches it at.
          '';
        };
      };

      # A non-gateway host is reached by the gateway over the tailnet only.
      # Its services must listen on an address reachable there (e.g. 0.0.0.0).
      config.networking.firewall.interfaces.tailscale0.allowedTCPPorts = mkIf (!isGateway) (
        map (s: s.port) services
      );

      config.assertions = [
        {
          assertion = all (s: (s.auth.mode == "oidc") == (s.auth.oidcClient != null)) services;
          message = "An fb.services OIDC client must be supplied exactly when auth.mode is oidc.";
        }
        {
          assertion = all (s: s.auth.mode == "forwardAuth" || s.auth.forwardAuthHeaders == [ ]) services;
          message = "fb.services forwardAuthHeaders require forwardAuth mode.";
        }
        {
          assertion =
            !isGateway || (config.fb.authelia.enable or false) || all (s: s.auth.mode == "none") exposed;
          message = "Authenticated fb.services require fb.authelia.enable.";
        }
        {
          assertion = !isGateway || dupeNames == [ ];
          message = "fb.services names must be unique; duplicates: ${toString dupeNames}";
        }
        {
          assertion = !isGateway || dupeSubdomains == [ ];
          message = "fb.services subdomains must be unique; duplicates: ${toString dupeSubdomains}";
        }
        {
          assertion = dupePorts == [ ];
          message = "fb.services ports must be unique on a host; duplicates: ${toString dupePorts}";
        }
      ];
    };
}
