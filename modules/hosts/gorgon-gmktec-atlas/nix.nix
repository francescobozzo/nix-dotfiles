{ inputs, ... }:
{
  flake.modules.nixos.atlas = {
    nixpkgs.config.allowUnfree = true;
    nixpkgs.config.rocmSupport = true;
    nixpkgs.hostPlatform = "x86_64-linux";

    # It's sometimes helpful to tell Nixpkgs which GFX targets to compile ROCm for.
    # You can usually find this by running `rocminfo` or checking your GPU's specs.
    # nixpkgs.config.rocmTargets = [ "gfx1151" ]; # Add your GPU's GFX here

    nixpkgs.overlays = [
      (final: _prev: rec {
        unstable = import inputs.nixpkgs-unstable {
          system = final.stdenv.hostPlatform.system;
          config = final.config;
          overlays = [
            # torch is only a test input of these (pulled in by immich-ml); with
            # rocmSupport it means building ROCm torch + aotriton from source.
            (_: prev: {
              pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
                (_: pyPrev: {
                  onnx-ir = pyPrev.onnx-ir.overridePythonAttrs { doCheck = false; };
                  onnxscript = pyPrev.onnxscript.overridePythonAttrs { doCheck = false; };
                  safetensors = pyPrev.safetensors.overridePythonAttrs { doCheck = false; };
                })
              ];
            })
          ];
        };
        rocmPackages = unstable.rocmPackages;
      })
    ];

    # https://wiki.nixos.org/wiki/Zed#Nix-ld_(recommended)
    programs.nix-ld.enable = true;

    nix = {
      enable = true;
      settings = {
        experimental-features = [ "nix-command" "flakes" ];
        # Trusted users can set substituters/keys and import unsigned paths: effectively root.
        trusted-users = [ "fbozzo" ]; # root is included by default
        # Don't hang on a slow/stalled binary cache: give up quickly and build locally.
        connect-timeout = 5;
        stalled-download-timeout = 30;
        fallback = true;
        substituters = [
          "https://nix-community.cachix.org"
          "https://cache.nixos.org/"
          "https://cache.numtide.com?priority=50" # after cache.nixos.org (40) and nix-community (41)
          "https://nix-amd-ai.cachix.org"
          "https://gufo.cachix.org"
          "https://herdr.cachix.org"
        ];
        trusted-public-keys = [
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
          "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
          "nix-amd-ai.cachix.org-1:F4OU4vw/lV2oiG6SBHZ+nqjl4EFJuqI4X9A7pvaBmhQ="
          "gufo.cachix.org-1:rfZe3n4lHINgyoACKzs5EthIZmBNvEyCCtufUpth0PE="
          "herdr.cachix.org-1:3nH7IStRsS0ASfdonA0DCRR2ZrSCeWitZ7Kwew0cR4I="
        ];
      };
      optimise.automatic = true;

      gc = {
        automatic = true;
        dates = "daily";
        options = "--delete-older-than 10d";
      };
    };

    system.stateVersion = "26.11";
  };
}
