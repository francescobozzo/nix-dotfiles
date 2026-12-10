{ lib, ... }:
{
  # deploy-rs output. flake-parts doesn't declare `flake.deploy`, so without this option
  # two hosts defining `flake.deploy.nodes.<name>` collide. Each host adds its own node.
  options.flake.deploy = lib.mkOption {
    type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.raw);
    default = { };
    description = "deploy-rs configuration; hosts add `nodes.<name>`.";
  };
}
