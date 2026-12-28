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
      # llama-swap proxies all models under one OpenAI endpoint; gufo audio and
      # video modality runners have no chat-completions surface, so exclude them.
      llamaModels = self.chatLlms;
      # Subagents running at once. Most local models serve 2 requests (gufo --sessions); extras queue.
      maxSubagents = 2;
    in
    {
      home.packages = [
        llm-agents.pi
      ];

      fb.herdr.integrations = [ "pi" ];

      home.file.".pi/agent/settings.json" = {
        text = builtins.toJSON {
          theme = "catppuccin-macchiato";
          hideThinkingBlock = false;
          enableInstallTelemetry = false;
          defaultProvider = "llama";
          defaultModel = "gufo-qwen3.8-flash-next";
          defaultThinkingLevel = "high";
          # This model has no "high"; pi would round it up to xhigh.
          modelThinkingLevels."llama/gufo-qwen3.8-flash-next" = "medium";
          # Compact early enough to leave ~32k output tokens (default 16384 leaves ~12k).
          compaction.reserveTokens = 40960;
          packages = [
            "npm:pi-direnv"
            "git:github.com/jonjonrankin/pi-caveman"
            "git:github.com/otahontas/pi-coding-agent-catppuccin"
            "npm:@juicesharp/rpiv-web-tools"
            "npm:pi-subagents@0.91.0"
          ];
          subagents = {
            # No defaultModel: subagents use the model of the session that launches them.
            # Despite the name, this keeps thinking on: it only drops the levels hardcoded in
            # the plugin's agents, so subagents use each model's default level from above.
            # Otherwise their "high" becomes xhigh on qwen3.8, which has no "high".
            disableThinking = true;
            # These need pi-web-access; web search here is rpiv-web-tools.
            agentOverrides = {
              scout.thinking = "low";
              researcher.disabled = true;
              evidence-auditor.disabled = true;
            };
          };
        };
      };

      home.file.".pi/agent/extensions/subagent/config.json".text = builtins.toJSON {
        parallel.concurrency = maxSubagents; # per parallel launch
        globalConcurrencyLimit = maxSubagents; # per run
        maxActiveAsyncRunsPerSession = maxSubagents; # background runs
      };

      # Global instructions, on top of each project's AGENTS.md.
      home.file.".pi/agent/AGENTS.md".text = ''
        # Environment
        - Machines are managed with Nix. For a missing tool use `nix shell nixpkgs#<pkg> -c <cmd>`; never install with brew, npm -g or pip.
        - Files that are symlinks into /nix/store are generated: change the Nix config, not the file.

        # Working style
        - Commit, push or rebuild a system only when asked.
        - The git tree may hold unrelated uncommitted changes: leave them alone.
        - A question gets an answer, not an edit.
        - Write `-` instead of an em dash.
        - Check facts in the source or docs instead of guessing, and say what you did not test.

        # Delegation
        - Broad searches (where something is handled, every caller of a function): launch a `scout`.
        - Large, self-contained changes: launch a `worker` with the goal. Independent parts can run in parallel.
        - Quick lookups and small edits: do them yourself.
        - Do web research yourself; subagents have no web tools.
        - Don't redo a subagent's work; read only the lines its report cites.
      '';

      home.file.".pi/agent/models.json" = {
        text = builtins.toJSON {
          providers = {
            llama = {
              baseUrl = "https://llama.fbozzo.dpdns.org/v1";
              api = "openai-completions";
              apiKey = "placeholder";
              models = map (
                m:
                {
                  id = m.name;
                  contextWindow = m.contextWindow;
                  # Pi defaults to 16384 (thinking included); it clamps this to the free context.
                  maxTokens = m.contextWindow;
                  input = [ "text" ] ++ (if m.supportImages then [ "image" ] else [ ]);
                }
                // (lib.optionalAttrs (m.reasoningEffort != null && m.reasoningEffort != [ ]) {
                  reasoning = true;
                  thinkingLevelMap = lib.listToAttrs (
                    map
                      (l: {
                        name = l;
                        value = if lib.elem l m.reasoningEffort then l else null;
                      })
                      [
                        "off"
                        "minimal"
                        "low"
                        "medium"
                        "high"
                        "xhigh"
                        "max"
                      ]
                  );
                })
              ) llamaModels;
            };
          };
        };
      };

      home.file.".config/rpiv-web-tools/config.json" = {
        text = builtins.toJSON {
          provider = "searxng";
          baseUrls.searxng = "https://search.fbozzo.dpdns.org";
          interceptors.github = {
            maxRepoSizeMB = 1000;
            cloneTimeoutSeconds = 90;
            clonePath = "/tmp";
          };
        };
      };
    };
}
