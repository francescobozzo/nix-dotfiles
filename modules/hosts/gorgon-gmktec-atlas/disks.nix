{ inputs, ... }:
{
  flake.modules.nixos.atlas = {
    # Btrfs mount options: https://btrfs.readthedocs.io/en/latest/ch-mount-options.html

    imports = [
      inputs.disko.nixosModules.disko
    ];
    disko.devices = {
      disk = {
        main = {
          type = "disk";
          device = "/dev/nvme0n1";
          content = {
            type = "gpt";
            partitions = {
              ESP = {
                label = "boot";
                name = "ESP";
                size = "512M";
                type = "EF00";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  mountpoint = "/boot";
                  mountOptions = [ "umask=0077" ];
                };
              };
              luks = {
                size = "100%";
                label = "cryptroot";
                content = {
                  type = "luks";
                  name = "cryptroot";
                  # Only read while formatting: nixos-anywhere copies the passphrase here
                  # via --disk-encryption-keys. Boot unlocks through a TPM2 token sealed to
                  # PCR 0, enrolled by hand (README, "LUKS + TPM2"): re-enroll after a BIOS update.
                  passwordFile = "/tmp/secret.key";
                  settings = {
                    allowDiscards = true;
                    bypassWorkqueues = true;
                  };
                  content = {
                    type = "btrfs";
                    extraArgs = [
                      "-L"
                      "nixos"
                      "-f"
                    ];
                    subvolumes = {
                      "/root" = {
                        mountpoint = "/";
                        mountOptions = [
                          "compress=zstd:3"
                          "noatime"
                          "noautodefrag"
                          "discard"
                          "ssd"
                        ];
                      };
                      "/home" = {
                        mountpoint = "/home";
                        mountOptions = [
                          "compress=zstd:3"
                          "noatime"
                          "noautodefrag"
                          "discard"
                          "ssd"
                        ];
                      };
                      "/nix" = {
                        mountpoint = "/nix";
                        mountOptions = [
                          "compress=zstd:3"
                          "noatime"
                          "noautodefrag"
                          "discard"
                          "ssd"
                        ];
                      };
                      "/var/log" = {
                        mountpoint = "/var/log";
                        mountOptions = [
                          "compress=zstd:3"
                          "noatime"
                          "noautodefrag"
                          "discard"
                          "ssd"
                        ];
                      };
                    };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
