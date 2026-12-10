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
        });
      };
    };
}
