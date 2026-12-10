{
  flake.modules.nixos.atlas =
    { pkgs, lib, ... }:
    {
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
