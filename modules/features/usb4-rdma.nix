{ inputs, ... }:
{
  # RDMA (ibverbs) over the USB4 cables between neos and atlas, through gufo's NixOS
  # module (gufo .devops/nix/usb4-rdma/, docs/two-machines.md). It brings the driver
  # from gufo's donnerkeule input. Accepted risk: donnerkeule is a research driver and
  # with iommu=pt (boot.nix, needed by the NPU) the NHIs' DMA is not contained; both
  # hosts trust each other.
  #
  # Per host: hardware.gufo-usb4-rdma.{address,h2h.enable,profiling,linkKick,metrics.enable}.
  flake.modules.nixos.usb4-rdma =
    {
      imports = [ inputs.gufo.nixosModules.usb4-rdma ];

      hardware.gufo-usb4-rdma = {
        enable = true;
        netdev.backend = "networkmanager";
        # gufo-usb4-tune and gufo-usb4-reset without a password (elevation: sudo, the
        # module picks the enabled one).
        tools.users = [ "fbozzo" ];
        # Over the tailnet: perftest's QP/GID exchange (18515, not authenticated) and the
        # gufo pair's rank 0 --tp-bind port 29630 with the next two (authenticated by
        # --tp-token-file).
        firewall = {
          interfaces = [ "tailscale0" ];
          ports = [
            18515
            29630
            29631
            29632
          ];
        };
      };

      # The boot-time check waits for all four rails (two cables) and fails otherwise: with
      # a cable down, every deploy then fails switch-to-configuration and rolls back. Keep
      # the module/verbs checks; link health is in gufo-usb4-status and the usb4_* metrics.
      hardware.thunderbolt-ibverbs.check.minReadyRails = null;
    };
}
