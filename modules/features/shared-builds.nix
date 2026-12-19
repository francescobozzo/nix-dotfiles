{ self, ... }:
{
  # Shared binary cache between the NixOS hosts.
  # Each host serves its store with harmonia and substitutes from its peers first,
  # so a derivation built on one host (e.g. the ROCm rebuilds) is downloaded by the others.
  # All hosts sign with the same key (homelab-cache-1, in neos-secrets.yaml).
  flake.modules.nixos.shared-builds =
    { config, lib, ... }:
    let
      port = 5000;
      # Every NixOS host that imports this module, this one included.
      caches = lib.filter (c: c.config.services.harmonia.cache.enable) (
        lib.attrValues self.nixosConfigurations
      );
      # The others, reached by their tailnet name.
      peers = lib.filter (c: c.config.fb.host.hostName != config.fb.host.hostName) caches;
      # Every cache is monitored at the address its peers use, so tailnet/DNS problems show too.
      cacheUrl = c: "http://${c.config.fb.host.tailnetFqdn}:${toString port}";
    in
    {
      sops.secrets.nix-cache-signing-key = { };

      nix.settings = {
        # Before cache.nixos.org (40): peers are on the LAN.
        substituters = map (c: "${cacheUrl c}?priority=30") peers;
        trusted-public-keys = [ "homelab-cache-1:VLSEjJZn56DPmEx9kZ34ITsQEiCQLj0u6arvKJWjs5o=" ];
      };

      services.harmonia.cache = {
        enable = true;
        signKeyPaths = [ config.sops.secrets.nix-cache-signing-key.path ];
        settings.bind = "[::]:${toString port}";
      };

      # Reachable over the tailnet only.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];

      # On the host running Prometheus: scrape every cache's /metrics (request counts and latency).
      services.prometheus.scrapeConfigs = lib.mkIf config.services.prometheus.enable [
        {
          job_name = "harmonia";
          static_configs = [
            {
              targets = map (c: "${c.config.fb.host.tailnetFqdn}:${toString port}") caches;
            }
          ];
        }
      ];

      # On the host running Gatus: alert on ntfy when a cache is down.
      services.gatus.settings.endpoints = lib.mkIf config.services.gatus.enable (
        map (c: {
          name = "harmonia-${c.config.fb.host.hostName}";
          group = "infrastructure";
          url = "${cacheUrl c}/health";
          interval = "5m";
          conditions = [
            "[STATUS] == 200"
            "[CONNECTED] == true"
            "[RESPONSE_TIME] < 500"
          ];
          alerts = [ { type = "ntfy"; } ];
        }) caches
      );
    };
}
