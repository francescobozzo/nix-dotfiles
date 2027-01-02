{
  # Per-host settings: each NixOS host imports this module and sets `fb.host`
  # in its own settings.nix. Only the option declarations are shared.
  flake.modules.nixos.host =
    { config, lib, ... }:
    with lib;
    {
      options.fb.host = {
        hostName = mkOption {
          type = types.str;
          description = "Host name (networking.hostName); also its tailnet MagicDNS name.";
        };
        tailnetDomain = mkOption {
          type = types.str;
          default = "tail5b5682.ts.net";
          description = "Tailscale MagicDNS suffix of the tailnet.";
        };
        tailnetFqdn = mkOption {
          type = types.str;
          readOnly = true;
          default = "${config.fb.host.hostName}.${config.fb.host.tailnetDomain}";
          defaultText = literalExpression ''"''${hostName}.''${tailnetDomain}"'';
          description = "The host's tailnet DNS name.";
        };
        ip = mkOption {
          type = types.str;
          description = "Static LAN IPv4 address of the host (/24).";
        };
        tailscaleIp = mkOption {
          type = types.str;
          description = "Tailscale IPv4 address of the host (`tailscale ip -4`).";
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
        ethernetInterfaces = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = ''
            Wired interface names, as shown by `ip link`, in order of preference.
            When non-empty, the host bonds them with Wi-Fi in active-backup mode:
            the first one is the primary link and Wi-Fi is the fallback.
          '';
        };
        gpuMemoryGiB = mkOption {
          type = types.ints.positive;
          description = ''
            Unified memory the iGPU may pin, in GiB (RAM minus what is reserved for the OS).
            Sets ttm.pages_limit (4 KiB pages), which amdgpu also takes as its GTT size.
          '';
        };
      };
    };
}
