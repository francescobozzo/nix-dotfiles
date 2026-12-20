{
  flake.modules.nixos.fd =
    {
      config,
      lib,
      modulesPath,
      pkgs,
      ...
    }:

    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      services.fwupd.enable = true;

      systemd.tmpfiles.rules = [
        "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
      ];

      hardware = {
        graphics.enable = true;
        amdgpu.initrd.enable = true;
        cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

        bluetooth = {
          enable = true;
          powerOnBoot = true;
          settings = {
            General = {
              Experimental = true;
              Privacy = "device";
              JustWorksRepairing = "always";
              Class = "0x000100";
              FastConnectable = true;
            };
          };
        };
      };

      # performance tuning
      services.tuned = {
        enable = true;
        # tuned-ppd (KDE power profiles) re-applies its saved base profile when it starts,
        # which put neos back in "balanced" after every boot. Map PPD "performance" to
        # accelerator-performance and make it the default, as on atlas.
        ppdSettings = {
          main.default = "performance";
          # Setting profiles replaces the whole default mapping: keep the other two.
          profiles = {
            balanced = "balanced";
            performance = "accelerator-performance";
            power-saver = "powersave";
          };
        };
        profiles = {
          strix-halo = {
            main = {
              include = "accelerator-performance"; # default: balanced
            };
          };
        };
      };
      systemd.services.tuned-set-profile = {
        description = "Set TuneD profile";
        after = [ "tuned.service" "tuned-ppd.service" ]; # run after tuned-ppd, not before
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.tuned}/bin/tuned-adm profile accelerator-performance";
        };
      };
    };
}
