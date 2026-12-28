{ self, ... }:
{
  flake.modules.nixos.atlas = {
    imports = [ self.modules.nixos.host ];

    fb.host = {
      hostName = "atlas";
      ip = "192.168.1.90";
      tailscaleIp = "100.75.249.5";
      nameservers = [
        "192.168.1.90" # pihole runs here
        "192.168.1.89" # pihole on neos, if atlas's is down
      ];
      wifiInterface = "wlp99s0";
      ethernetInterfaces = [
        "eno1" # preferred
        "enp98s0"
      ];
      gpuMemoryGiB = 183; # ~187 GiB visible to Linux, ~4 GiB reserved for the OS (as on neos)
    };
  };
}
