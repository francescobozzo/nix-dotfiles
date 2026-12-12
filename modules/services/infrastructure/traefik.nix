{
  flake.modules.nixos.traefik =
    { config, lib, ... }:
    {
      services.whoami = {
        enable = true;
        port = 15558;
      };

      networking.firewall.allowedTCPPorts = [
        443
      ];

      services.traefik = {
        enable = true;

        environmentFiles = [
          config.sops.secrets.traefik.path
        ];

        staticConfigOptions = {
          global = {
            checkNewVersion = false;
            sendAnonymousUsage = false;
          };
          metrics = {
            prometheus = {
              addRoutersLabels = true;
              addServicesLabels = true;
              entryPoint = "metrics";
            };
          };
          entryPoints = {
            metrics = {
              address = ":8082";
            };
            web = {
              address = ":80";
              asDefault = true;
              http.sanitizePath = true;
              http.redirections.entrypoint = {
                to = "websecure";
                scheme = "https";
              };
            };

            websecure = {
              address = ":443";
              asDefault = true;
              http.sanitizePath = true;
              http.tls = {
                certResolver = "letsencrypt";
                domains = [
                  {
                    main = "fbozzo.dpdns.org";
                    sans = [ "*.fbozzo.dpdns.org" ];
                  }
                ];
              };
            };
          };

          log = {
            level = "INFO";
            filePath = "${config.services.traefik.dataDir}/traefik.log";
            format = "json";
          };
          accessLog = {
            filePath = "${config.services.traefik.dataDir}/access.json";
            format = "json";
            bufferingSize = 0; # collect logs as in-memory buffer before writing into log file
            fields = {
              headers = {
                defaultMode = "drop"; # drop all headers per default
                names = {
                  User-Agent = "keep"; # log user agent strings
                };
              };
            };
          };

          # https://go-acme.github.io/lego/dns/cloudflare/index.html
          certificatesResolvers.letsencrypt.acme = {
            email = "francesco.bozzo.99@gmail.com";
            storage = "${config.services.traefik.dataDir}/acme.json";
            dnsChallenge = {
              provider = "cloudflare";
              delaybeforecheck = "0s";
              resolvers = [
                "1.1.1.1:53"
                "8.8.8.8:53"
              ];
            };
          };
          serversTransport = {
            insecureSkipVerify = true; # client ---HTTPS--> traefik ---HTTP--> service
          };

          api = {
            insecure = true;
            dashboard = true;
            debug = false;
          };
        };

        dynamicConfigOptions = {
          http.routers = builtins.listToAttrs (
            map (service: {
              name = service.name;
              value = {
                entryPoints = [ "websecure" ];
                rule = "Host(`${service.subdomain}.fbozzo.dpdns.org`)";
                service = service.name;
                middlewares = lib.optional (service.auth.mode == "forwardAuth") "${service.name}-auth";
              };
            }) config.fb.exposedServices
          );

          http.middlewares =
            lib.mkIf (lib.any (service: service.auth.mode == "forwardAuth") config.fb.exposedServices)
              (
                builtins.listToAttrs (
                  map (service: {
                    name = "${service.name}-auth";
                    value.forwardAuth = {
                      address = "http://127.0.0.1:${toString config.fb.authelia.port}/api/authz/forward-auth";
                      trustForwardHeader = true;
                      authResponseHeaders = service.auth.forwardAuthHeaders;
                    };
                  }) (builtins.filter (service: service.auth.mode == "forwardAuth") config.fb.exposedServices)
                )
              );

          http.services = builtins.listToAttrs (
            map (service: {
              name = service.name;
              value = {
                loadBalancer.servers = [
                  { url = "http://${service.address}:${toString service.port}"; }
                ];
              };
            }) config.fb.exposedServices
          );
        };
      };

      fb.services = [
        {
          name = "whoami";
          port = config.services.whoami.port;
          category = "misc";
          icon = "mdi:account";
        }
      ];
    };
}
