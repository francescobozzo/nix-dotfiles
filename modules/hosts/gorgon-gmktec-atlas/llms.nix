{ self, ... }:
{
  # atlas serves the registry models with `host = "atlas"` (modules/features/llm-models.nix);
  # neos's llama-swap reaches them as peer models over the tailnet.
  flake.modules.nixos.atlas =
    { config, ... }:
    {
      imports = [ self.modules.nixos.llama-swap ];

      services.llama-swap.listenAddress = "0.0.0.0";
      # Tailnet only: neos proxies to fb.host.tailnetFqdn:11435.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ config.services.llama-swap.port ];
    };
}
