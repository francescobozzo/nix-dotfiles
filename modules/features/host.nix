{
  # Per-host settings: each NixOS host imports this module and sets `fb.host`
  # in its own settings.nix. Only the option declarations are shared.
  flake.modules.nixos.host =
    { lib, ... }:
    with lib;
    {
      options.fb.host = {
        ip = mkOption {
          type = types.str;
          description = "Static LAN IPv4 address of the host (/24).";
        };
        gateway = mkOption {
          type = types.str;
          default = "192.168.1.254";
          description = "LAN default gateway (the modem).";
        };
        nameservers = mkOption {
          type = types.listOf types.str;
          description = "DNS servers, in order of preference.";
        };
        wifiInterface = mkOption {
          type = types.str;
          description = "Wi-Fi interface name, as shown by `ip link`.";
        };
        gpuMemoryGiB = mkOption {
          type = types.ints.positive;
          description = ''
            Unified memory the iGPU may pin, in GiB (RAM minus what is reserved for the OS).
            Sets amdgpu.gttsize (MiB) and ttm.pages_limit (4 KiB pages).
          '';
        };
      };
    };
}
