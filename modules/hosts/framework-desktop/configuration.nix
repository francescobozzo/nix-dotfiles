{ inputs, self, ... }:
{
  flake.nixosConfigurations.neos = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
      self.modules.nixos.fd
      self.modules.nixos.shared-builds
      self.modules.nixos.usb4-rdma
      self.modules.nixos.home-manager
      {
        # RDMA over the USB4 cables to atlas (modules/features/usb4-rdma.nix).
        hardware.gufo-usb4-rdma.address = "192.168.240.1/24";
        # Framework board: in gufo's verifiedBoards as "FRANMFCP06|03.05", the BIOS neos runs
        # (flashed 2026-12-20). Another BIOS version turns H2H off until it is added there.
        hardware.gufo-usb4-rdma.h2h.enable = true;
        # tbv_perf tracepoints; idle cost is one static branch per exchange.
        hardware.gufo-usb4-rdma.profiling = true;
        # usb4_* metrics for node_exporter: neos runs prometheus (atlas has no node_exporter).
        hardware.gufo-usb4-rdma.metrics.enable = true;
      }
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
