{
  flake.modules.nixos.fd =
    { config, pkgs, modulesPath, ... }:
    {
      imports = [
        (modulesPath + "/profiles/qemu-guest.nix")
      ];
      boot = {
        # Use the systemd-boot EFI boot loader.
        loader.systemd-boot.enable = true;
        loader.efi.canTouchEfiVariables = true;

        # kernel
        kernelPackages = pkgs.linuxPackages_latest;
        initrd = {
          availableKernelModules = [
            "nvme"
            "xhci_pci"
            "thunderbolt"
            "usbhid"
            "uas"
            "sd_mod"
          ];
          kernelModules = [ "amdgpu" ];
        };
        kernelModules = [ "kvm-amd" ];
        extraModulePackages = [ ];
        kernelParams = [
          "nohibernate"
          # Cap iGPU unified/pinned memory to fb.host.gpuMemoryGiB (see settings.nix)
          "amdgpu.gttsize=${toString (config.fb.host.gpuMemoryGiB * 1024)}" # MiB
          "ttm.pages_limit=${toString (config.fb.host.gpuMemoryGiB * 262144)}" # 4 KiB pages
          # "amd_iommu=off" # Disables IOMMU for lower latency
          "amd_iommu=on" # Required for XDNA / NPU SVA binding, required for NPU
          "iommu=pt" # Passthrough mode for better performance, required for NPU
        ];
      };
    };
}
