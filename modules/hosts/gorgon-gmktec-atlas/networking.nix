{
  flake.modules.nixos.atlas =
    { config, lib, ... }:
    let
      inherit (config.fb.host)
        hostName
        ip
        gateway
        nameservers
        wifiInterface
        ;
    in
    {
      networking = {
        inherit hostName;
        useDHCP = false;
        defaultGateway = gateway;
        inherit nameservers;

        interfaces.${wifiInterface} = {
          ipv4.addresses = [
            {
              address = ip;
              prefixLength = 24;
            }
          ];
        };

        networkmanager = {
          enable = true;
          wifi.powersave = false; # solve occasional pihole high dns resolution latency (> 5 seconds)
          ensureProfiles = {
            environmentFiles = [
              config.sops.secrets.wifi.path
            ];
            profiles."HomeNetwork" = {
              connection = {
                id = "HomeNetwork";
                type = "wifi";
                autoconnect = true;
              };

              wifi = {
                mode = "infrastructure";
                ssid = "$WIFI_SSID";
              };

              ipv4 = {
                address1 = "${ip}/24";
                dns = lib.concatStringsSep ";" nameservers;
                inherit gateway;
                method = "manual";
              };

              wifi-security = {
                key-mgmt = "wpa-psk"; # WPA2
                psk = "$WIFI_PSW";
              };
            };
          };
        };
      };

      # atlas is Wi-Fi only: restarting NetworkManager during switch-to-configuration
      # drops the deploy SSH session and triggers a rollback. Pick up NM changes on reboot.
      systemd.services.NetworkManager.restartIfChanged = false;

      services.tailscale.enable = true;

      services.openssh.enable = true;

      services.fail2ban = {
        enable = true;
        maxretry = 5;
        ignoreIP = [
          "10.0.0.0/8"
          "172.16.0.0/12"
          "192.168.0.0/16"
          "100.64.0.0/10" # https://tailscale.com/kb/1304/ip-pool
        ];
        bantime = "24h"; # Ban IPs for one day on the first ban
        bantime-increment = {
          enable = true; # Enable increment of bantime after each violation
          multipliers = "1 2 4 8 16 32 64";
          maxtime = "168h"; # Do not ban for more than 1 week
          overalljails = true; # Calculate the bantime based on all the violations
        };
        jails = { }; # TODO: add reverse proxy
      };
    };
}
