{ self, ... }:
{
  flake.modules.homeManager.ssh =
    { lib, pkgs, ... }:
    {
      programs.ssh = {
        enable = true;

        enableDefaultConfig = false;

        settings = {
          "github.com" = {
            HostName = "github.com";
            IdentityFile = "~/.ssh/id_ed25519";
            AddKeysToAgent = "yes";
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { UseKeychain = "yes"; };
        }
        # One entry per NixOS host in this flake (neos, atlas, ...): new hosts get one automatically.
        # No HostName: the name resolves via pihole on the LAN and via Tailscale elsewhere.
        // lib.genAttrs (builtins.attrNames self.nixosConfigurations) (_: {
          AddKeysToAgent = "yes";
          SetEnv = {
            TERM = "xterm-256color";
          };
        })
        # deploy-rs connects to the LAN IPs; away from home, reach the host through Tailscale.
        # Not in the deploy nodes' sshOpts: deploy-rs has a single hostname and no fallback.
        # Darwin only: `-G` (connect timeout) is an option of macOS's nc.
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (
          lib.mapAttrs' (
            name: nixos:
            let
              inherit (nixos.config.fb.host) ip tailscaleIp;
            in
            lib.nameValuePair "${name}-tailscale-fallback" {
              header = ''Match host ${ip} exec "! /usr/bin/nc -z -G 2 ${ip} 22 >/dev/null 2>&1"'';
              HostName = tailscaleIp;
              HostKeyAlias = name;
            }
          ) self.nixosConfigurations
        );
      };
    };
}
