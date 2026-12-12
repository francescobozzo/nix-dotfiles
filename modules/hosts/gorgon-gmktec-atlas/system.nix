{ self, ... }:
{
  flake.modules.nixos.atlas =
    { pkgs, lib, ... }:
    {
      # Services declared here in fb.services are published by neos's traefik
      # (as <subdomain>.fbozzo.dpdns.org) and reached over the tailnet.
      imports = [
        self.modules.nixos.fb-services
        self.modules.nixos.pihole # DNS only: fallback for neos's
      ];

      programs.zsh.enable = true;
      programs.ssh.startAgent = true;

      environment.systemPackages = map lib.lowPrio [
        pkgs.curl
        pkgs.gitMinimal
        pkgs.amdgpu_top
        pkgs.tpm2-tss
        # pkgs.rocmPackages.amdsmi
        pkgs.rocmPackages.rocm-smi
        pkgs.rocmPackages.rocminfo
        pkgs.btop-rocm
        pkgs.ryzenadj
      ];

      time.timeZone = "Europe/Rome";
    };
}
