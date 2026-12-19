{ inputs, self, ... }:
{
  flake.nixosConfigurations.atlas = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      # No GMKtec-specific nixos-hardware module: use the generic AMD ones
      inputs.nixos-hardware.nixosModules.common-cpu-amd
      inputs.nixos-hardware.nixosModules.common-cpu-amd-pstate
      inputs.nixos-hardware.nixosModules.common-gpu-amd
      inputs.nixos-hardware.nixosModules.common-pc-ssd
      self.modules.nixos.atlas
      self.modules.nixos.shared-builds
      self.modules.nixos.home-manager
    ];
  };

  # deployChecks for this node come from the flake.checks in framework-desktop/configuration.nix
  flake.deploy.nodes.atlas = {
    hostname = "192.168.1.90";
    sshUser = "root";
    sudo = "doas -u";
    sshOpts = [
      "-o"
      "HostKeyAlias=atlas"
    ];
    magicRollback = true;
    autoRollback = true;
    fastConnection = false;
    remoteBuild = true;
    profiles.system = {
      user = "root";
      path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.atlas;
    };
  };
}
