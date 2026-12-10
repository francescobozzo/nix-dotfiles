{ inputs, ... }:
{
  flake.modules.nixos.atlas =
    { pkgs, ... }:
    {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      environment.systemPackages = with pkgs; [
        sops
        age
      ];

      sops = {
        # atlas reuses neos's SSH host key, so it decrypts neos-secrets.yaml with the same age key.
        # Declare only the secrets atlas needs (ssh-authorized-keys-* are in users/users.nix).
        defaultSopsFile = ../../../secrets/neos-secrets.yaml;
        defaultSopsFormat = "yaml";
        age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

        secrets = {
          wifi.restartUnits = [ "NetworkManager.service" ];
        };
      };
    };
}
