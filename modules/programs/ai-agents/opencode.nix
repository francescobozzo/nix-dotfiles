{ self, inputs, ... }:
{
  flake.modules.homeManager.ai-agents =
    {
      pkgs,
      lib,
      ...
    }:
    let
      llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
      llamaModels = self.chatLlms;
    in
    {
      programs.opencode = {
        enable = true;
        package = llm-agents.opencode;
        # OpenCode 2: cli.json replaces tui.json. Keep it writable so herdr can
        # register its plugin there; declarative CLI settings are layered in via
        # OPENCODE_CLI_CONFIG_CONTENT.
        mutableSettings = true;
        cli.theme.name = "catppuccin-macchiato";
        settings = {
          provider = {
            llama = {
              npm = "@ai-sdk/openai-compatible";
              name = "llama (local)";
              options.baseURL = "https://llama.fbozzo.dpdns.org/v1";
              # expected structure -> models = { "qwen3.5:9b" = { name = "qwen3.5:9b"; }; };
              models = lib.listToAttrs (
                map (m: {
                  name = m.name;
                  value = {
                    name = m.name;
                  };
                }) llamaModels
              );
            };
          };
        };
      };
      fb.herdr.integrations = [ "opencode" ];
    };
}
