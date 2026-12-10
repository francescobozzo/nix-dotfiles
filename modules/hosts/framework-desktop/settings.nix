{ self, ... }:
{
  flake.modules.nixos.fd = {
    imports = [ self.modules.nixos.host ];

    fb.host = {
      ip = "192.168.1.89";
      nameservers = [ "192.168.1.89" ]; # pihole runs here
      wifiInterface = "wlp192s0";
      gpuMemoryGiB = 124; # 128 GiB RAM, 4 GiB reserved for the OS
    };
  };
}
