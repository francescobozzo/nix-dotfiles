{
  # Shared model storage, laid out like neos (see services/ai/llama-swap.nix):
  # group-writable by `llm`, setgid + default ACLs so new files stay group-writable.
  flake.modules.nixos.atlas =
    { config, ... }:
    let
      llmGroup = "llm";
      llmPath = "/var/llms";
      user = config.users.users.fbozzo.name;
    in
    {
      users.groups.${llmGroup} = { };
      users.users.fbozzo.extraGroups = [ llmGroup ];

      # huggingface-cli / transformers / llama.cpp -hf download here
      environment.sessionVariables.HF_HOME = "${llmPath}/huggingface";

      systemd.tmpfiles.rules = [
        "d ${llmPath} 2770 ${user} ${llmGroup} - -"
        "d ${llmPath}/huggingface 2770 ${user} ${llmGroup} - -"
        "a+ ${llmPath} - - - - default:group:${llmGroup}:rwx"
        "a+ ${llmPath} - - - - default:group::rwx"
        "a+ ${llmPath}/huggingface - - - - default:group:${llmGroup}:rwx,default:group::rwx"
      ];
    };
}
