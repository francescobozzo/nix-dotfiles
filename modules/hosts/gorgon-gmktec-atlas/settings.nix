{ self, ... }:
{
  flake.modules.nixos.atlas = {
    imports = [ self.modules.nixos.host ];

    fb.host = {
      hostName = "atlas";
      ip = "192.168.1.90";
      nameservers = [
        "192.168.1.89" # pihole on neos
        "192.168.1.254" # modem, if neos is down
      ];
      wifiInterface = "wlp99s0";
      gpuMemoryGiB = 183; # ~187 GiB visible to Linux, ~4 GiB reserved for the OS (as on neos)
    };
  };
}
