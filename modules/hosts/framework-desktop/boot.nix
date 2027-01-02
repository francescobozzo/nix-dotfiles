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
          # Cap iGPU unified/pinned memory to fb.host.gpuMemoryGiB (see settings.nix).
          # amdgpu also takes this as its GTT size; amdgpu.gttsize is deprecated.
          "ttm.pages_limit=${toString (config.fb.host.gpuMemoryGiB * 262144)}" # 4 KiB pages
          # Passthrough mode, required for NPU SVA/PASID. The AMD IOMMU is on by default
          # ("amd_iommu=on" is not a valid option); never set amd_iommu=off, it breaks the NPU.
          "iommu=pt"
        ];
      };
    };
}
