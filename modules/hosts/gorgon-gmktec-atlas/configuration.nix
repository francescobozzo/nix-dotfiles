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
      self.modules.nixos.usb4-rdma
      self.modules.nixos.home-manager
      {
        # RDMA over the USB4 cables to neos (modules/features/usb4-rdma.nix).
        hardware.gufo-usb4-rdma.address = "192.168.240.2/24";
        # H2H on the EVO-X5 Pro (Gorgon Halo, AGESA GorgonHaloPI-FP11 1.0.0.0b, SMU 100.129.0):
        # not in gufo's verifiedBoards (EVO-X2 and Framework only), so this is an experiment.
        # Same die as Strix Halo (family 26 model 112 stepping 0), same NHIs (1022:158d/158e at
        # .5/.6), BIOS mailbox at the same SMN addresses with BIOS interface version 25, and
        # bos_usb4h2h test_only=1 answered 0x1234 -> 0x1235 (2026-12-20). A hang is caught by
        # the SP5100 TCO watchdog the module arms, and the marker skips H2H on the next boot.
        hardware.gufo-usb4-rdma.h2h.enable = true;
        # Setting the list replaces gufo's default: keep its two entries. The BIOS version
        # has a trailing space in DMI, and h2h-boot.sh matches it byte for byte.
        hardware.gufo-usb4-rdma.h2h.verifiedBoards = [
          "FRANMFCP06|03.05" # Framework Desktop
          "GMKtec|EVO-X2 1.12" # GMKtec EVO-X2 (Sixunited AXB35-02 board)
          "EVO-X5 Pro|EVO-X5 Pro V1.01 " # GMKtec EVO-X5 Pro (atlas), experimental
        ];
        # Use the AMD USB4 ports (NHIs 1022:158d/158e, thunderbolt domain1/2), not the
        # Intel Thunderbolt 5 controller (8086:5781, domain0).
        # tbv_perf tracepoints; idle cost is one static branch per exchange.
        hardware.gufo-usb4-rdma.profiling = true;
        # No linkKick on atlas: gufo's link-kick.sh (36e0ae5) resets every thunderbolt domain
        # without a link, the Intel TB5 NHI too, and its EXIT trap rebinds only the Strix
        # Halo NHIs, so the TB5 controller stayed unbound (2026-12-20, reset method 'acpi'
        # unsupported). neos has no other NHI, but it is the infra host: no kicks there either.
      }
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
