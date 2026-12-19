{ inputs, self, ... }:
{
  flake.nixosConfigurations.neos = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
      self.modules.nixos.fd
      self.modules.nixos.shared-builds
      self.modules.nixos.home-manager
    ];
  };

  flake.deploy.nodes.neos = {
    # Connect by IP: the deployer's DNS is pihole on this host, which restarts during
    # activation and would make the magic-rollback confirmation fail to resolve "neos".
    hostname = "192.168.1.89";
    sshUser = "root";
    sudo = "doas -u";
    sshOpts = [
      "-o"
      "HostKeyAlias=neos" # reuse the known_hosts entry for "neos"
    ];
    magicRollback = true;
    confirmTimeout = 90; # leave time for pihole/traefik to come back before rolling back
    autoRollback = true;
    fastConnection = false;
    remoteBuild = true;
    profiles.system = {
      user = "root";
      path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.neos;
    };
  };

  # This is highly advised, and will prevent many possible mistakes
  # Only for the deployed node's system: the checks realise the whole neos closure,
  # which can't be built on aarch64-darwin (e.g. local-only writeText files).
  flake.checks.x86_64-linux = inputs.deploy-rs.lib.x86_64-linux.deployChecks self.deploy;
}
