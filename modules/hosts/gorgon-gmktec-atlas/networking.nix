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
        ethernetInterfaces
        ;
      bond = "bond0";
      # Membership of a profile in the bond: ports carry no IP configuration of their own.
      bondPort = {
        controller = bond;
        port-type = "bond";
        autoconnect = true;
      };
    in
    {
      networking = {
        inherit hostName;
        useDHCP = false;
        defaultGateway = gateway;
        inherit nameservers;

        networkmanager = {
          enable = true;
          wifi.powersave = false; # solve occasional pihole high dns resolution latency (> 5 seconds)
          # No automatic "Wired connection N" DHCP profiles: the wired ports belong to the bond.
          settings.main.no-auto-default = "*";
          ensureProfiles = {
            environmentFiles = [
              config.sops.secrets.wifi.path
            ];
            profiles = {
              # Active-backup bond holding the static IP: the first wired port is the primary,
              # the bond moves to another port with link (wired or Wi-Fi) when it goes down,
              # and back to the primary when it returns.
              ${bond} = {
                connection = {
                  id = bond;
                  type = "bond";
                  interface-name = bond;
                  autoconnect = true;
                  autoconnect-ports = 1;
                };
                bond = {
                  mode = "active-backup";
                  primary = lib.head ethernetInterfaces;
                  miimon = 100;
                  # A Wi-Fi station only sends frames from its own MAC: the bond takes the MAC
                  # of whichever port is active instead of imposing one on all of them.
                  fail_over_mac = "active";
                };
                ipv4 = {
                  address1 = "${ip}/24";
                  dns = lib.concatStringsSep ";" nameservers;
                  inherit gateway;
                  method = "manual";
                };
              };

              "HomeNetwork" = {
                connection = bondPort // {
                  id = "HomeNetwork";
                  type = "wifi";
                  interface-name = wifiInterface;
                };

                wifi = {
                  mode = "infrastructure";
                  ssid = "$WIFI_SSID";
                };

                wifi-security = {
                  key-mgmt = "wpa-psk"; # WPA2
                  psk = "$WIFI_PSW";
                };
              };
            }
            // lib.listToAttrs (
              map (iface: {
                name = "${bond}-${iface}";
                value.connection = bondPort // {
                  id = "${bond}-${iface}";
                  type = "ethernet";
                  interface-name = iface;
                };
              }) ethernetInterfaces
            );
          };
        };
      };

      # Restarting NetworkManager during switch-to-configuration drops the deploy SSH session
      # and triggers a rollback. Pick up NM changes on reboot.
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
