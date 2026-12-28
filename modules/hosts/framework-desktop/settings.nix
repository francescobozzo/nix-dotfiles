{ self, ... }:
{
  flake.modules.nixos.fd = {
    imports = [ self.modules.nixos.host ];

    fb.host = {
      hostName = "neos";
      ip = "192.168.1.89";
      tailscaleIp = "100.76.213.79";
      nameservers = [
        "192.168.1.89" # pihole runs here
        "192.168.1.90" # pihole on atlas, if neos's is down
      ];
      wifiInterface = "wlp192s0";
      ethernetInterfaces = [ "enp191s0" ];
      gpuMemoryGiB = 124; # 128 GiB RAM, 4 GiB reserved for the OS
    };
  };
}
