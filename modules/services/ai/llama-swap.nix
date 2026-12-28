{ inputs, self, ... }:
{
  # llama-swap with the local (llama-server, gufo) models of this host, as given by
  # each model's `host`. Imported by every llama-swap host (neos through `ai`, atlas).
  flake.modules.nixos.llama-swap =
    {
      config,
      pkgs,
      fbLlamaCpp,
      lib,
      ...
    }:
    let
      llama-server = lib.getExe' fbLlamaCpp "llama-server";
      llmGroup = "llm";
      llmPath = "/var/llms";
      localModels = lib.filter (m: m.host == config.fb.host.hostName) self.llms;
      llamaModels = lib.filter (m: m.provider == "llama-server") localModels;
      gufoModels = lib.filter (m: m.provider == "gufo" && m.tpRank0Host == null) localModels;

      # Models split across two hosts (gufo TP=2). Clients reach them on rank 1's host:
      #   llama-swap (m.host) -> llama-swap (m.tpRank0Host) /upstream/<name>-rank0 -> rank 0
      # Rank 1's health check is that same URL, so loading rank 1 also loads rank 0. Going
      # through the other llama-swap makes it evict its own models first, and not evict rank 0
      # during a request. When one rank stops, the other exits and frees its memory.
      rank1Models = lib.filter (m: m.tpRank0Host != null) localModels;
      rank0Models = lib.filter (m: m.tpRank0Host == config.fb.host.hostName) self.llms;
      rank0Name = m: "${m.name}-rank0";
      rank0Config =
        m:
        lib.findFirst (c: c.fb.host.hostName == m.tpRank0Host)
          (throw "LLM ${m.name}: tpRank0Host \"${m.tpRank0Host}\" is not a NixOS host")
          (map (c: c.config) (lib.attrValues self.nixosConfigurations));
      hasTpModels = rank0Models != [ ] || rank1Models != [ ];
      tpArgs =
        m: rank:
        " --tp-world-size 2 --tp-rank ${toString rank}"
        + " ${if rank == 0 then "--tp-bind" else "--tp-peer"} ${(rank0Config m).fb.host.tailscaleIp}:29630" # opened in usb4-rdma.nix
        + " --tp-token-file ${config.sops.secrets.gufo-tp-token.path}";
      tpSettings = {
        # libibverbs with the usb4_rdma provider; gufo's own has no such provider.
        env = [
          "LD_LIBRARY_PATH=${lib.getLib config.hardware.thunderbolt-ibverbs.userspaceTools.package}/lib"
        ];
        checkEndpoint = "/v1/models";
        unloadTimeout = 60; # time for the ranks to say goodbye
      };
      gufo = inputs.gufo.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
        extensions = [
          inputs.lfm3-gufo-extension
        ];
      };

      # Build the gufo serve command line via gufo's mkGufoServe. llama-swap
      # passes the listen port through the PORT env var; mkGufoServe supports
      # raw "$VAR" env references for --port. mkGufoServe covers all gufo
      # modalities (llm/image/video/embedding/tts/asr/decision); extra flags (speculative,
      # video --root/--ttl) ride on m.extraArgs.
      mkGufoCmd =
        m:
        inputs.gufo.lib.mkGufoServe {
          system = pkgs.stdenv.hostPlatform.system;
          inherit gufo;
          modality = if m.modality == null then "llm" else m.modality;
          model = m.modelPath;
          servedModelName = m.name;
          context = m.contextWindow;
          port = "\${PORT}";
        }
        + (if m.extraArgs == "" then "" else " " + m.extraArgs);
    in
    {
      services.llama-swap = {
        enable = true;
        port = 11435;
        package = pkgs.unstable.llama-swap;
        settings = {
          healthCheckTimeout = 3600; # increase health check timeout to 1 hour to accommodate large model downloads
          sendLoadingState = true;

          models =
            lib.listToAttrs (
              builtins.map (m: {
                name = m.name;
                value = {
                  cmd = "${llama-server} --port \${PORT} -hf ${m.huggingFace} -c ${toString m.contextWindow} ${m.extraArgs}";
                };
              }) llamaModels
            )
            // lib.listToAttrs (
              builtins.map (m: {
                name = m.name;
                value = {
                  cmd = mkGufoCmd m;
                  checkEndpoint = "/v1/models";
                  timeouts = {
                    responseHeader = 600;
                  };
                };
              }) gufoModels
            )
            // lib.listToAttrs (
              map (m: {
                name = rank0Name m;
                value = tpSettings // {
                  cmd = mkGufoCmd m + tpArgs m 0;
                  unlisted = true;
                  timeouts.responseHeader = 600;
                };
              }) rank0Models
            )
            // lib.listToAttrs (
              map (m: {
                name = m.name;
                value = tpSettings // {
                  cmd = mkGufoCmd m + tpArgs m 1;
                  proxy =
                    let
                      c = rank0Config m;
                    in
                    "http://${c.fb.host.tailnetFqdn}:${toString c.services.llama-swap.port}/upstream/${rank0Name m}";
                  # The health check waits for rank 0's load (hashing on the first start included).
                  timeouts.responseHeader = 3600;
                };
              }) rank1Models
            );
        };
      };

      # Shared secret of the pair; gufo wants it private to the user that runs it.
      sops.secrets.gufo-tp-token = lib.mkIf hasTpModels {
        owner = config.users.users.llama-swap.name;
        mode = "0400";
      };

      users.groups.${llmGroup} = { };
      users.users.fbozzo.extraGroups = [
        llmGroup # required for llama-bench
        "video"
        "render"
      ];

      # Unlimited memlock for NPU buffers when running gufo interactively
      # (the llama-swap service sets LimitMEMLOCK itself).
      security.pam.loginLimits = [
        {
          domain = "@render";
          type = "-";
          item = "memlock";
          value = "unlimited";
        }
      ];

      environment.sessionVariables.HF_HOME = "${llmPath}/huggingface";

      systemd.tmpfiles.rules = [
        "d ${llmPath} 2770 ${config.users.users.fbozzo.name} ${llmGroup} - -"
        "d ${llmPath}/huggingface 2770 ${config.users.users.fbozzo.name} ${llmGroup} - -"
        "a+ ${llmPath} - - - - default:group:${llmGroup}:rwx"
        "a+ ${llmPath} - - - - default:group::rwx"
      ];

      systemd.services.llama-swap = {
        environment = {
          HF_HOME = config.environment.sessionVariables.HF_HOME;
          # Upstream derives LLAMA_CACHE from CacheDirectory; keep models in the shared HF hub.
          LLAMA_CACHE = lib.mkForce "${config.environment.sessionVariables.HF_HOME}/hub";
        };
        serviceConfig = {
          CacheDirectory = lib.mkForce "llama.cpp"; # upstream defaults to "llama-swap"; XDG_CACHE_HOME follows it
          DynamicUser = lib.mkForce false;
          User = "llama-swap";
          Group = llmGroup;
          BindPaths = [ llmPath ];
          LimitMEMLOCK = "infinity"; # NPU buffer allocation (gufo --npu)
        };
      };
      users.users.llama-swap = {
        isSystemUser = true;
        group = llmGroup;
        description = "llama-swap service user";
        extraGroups = [
          "video"
          "render"
        ];
      };

      environment.systemPackages = [
        fbLlamaCpp
        gufo
        pkgs.unstable.python314Packages.huggingface-hub
      ];
    };

  # neos only: the public entry point. Adds OpenRouter and the other llama-swap
  # hosts as peers, so every model in the registry is reachable from here.
  flake.modules.nixos.ai =
    {
      config,
      lib,
      ...
    }:
    let
      # Every other NixOS host running llama-swap, keyed by fb.host.hostName.
      llamaSwapHosts = lib.mapAttrs' (_: c: lib.nameValuePair c.config.fb.host.hostName c.config) (
        lib.filterAttrs (_: c: c.config.services.llama-swap.enable) self.nixosConfigurations
      );
      remoteHosts = lib.filterAttrs (h: _: h != config.fb.host.hostName) llamaSwapHosts;
      localModels = lib.filter (m: m.provider != "openrouter") self.llms;
      modelsOn = h: map (m: m.name) (lib.filter (m: m.host == h) localModels);
    in
    {
      imports = [ self.modules.nixos.llama-swap ];

      assertions = map (m: {
        assertion = llamaSwapHosts ? ${m.host};
        message = "LLM ${m.name}: host \"${m.host}\" is not a NixOS host running llama-swap (${lib.concatStringsSep ", " (lib.attrNames llamaSwapHosts)}).";
      }) localModels;

      services.llama-swap = {
        # Build-time `llama-swap -validate` fails on ${env.OPENROUTER_KEY}, which is
        # only provided at runtime via the sops EnvironmentFile.
        validateConfigFile = false;
        settings.peers = {
          openrouter = {
            proxy = "https://openrouter.ai/api";
            apiKey = "\${env.OPENROUTER_KEY}";
            models = map (m: m.name) (lib.filter (m: m.provider == "openrouter") self.llms);

            # https://openrouter.ai/docs/guides/features/zdr
            # filters.setParams.provider = {
            #   data_collection = "deny";
            #   zdr = true;
            # };
          };
        }
        # Other hosts' llama-swap, over the tailnet. That host swaps its own models.
        // lib.mapAttrs (h: c: {
          proxy = "http://${c.fb.host.tailnetFqdn}:${toString c.services.llama-swap.port}";
          models = modelsOn h;
          timeouts.responseHeader = 600; # cold start of a large model on the peer
        }) (lib.filterAttrs (h: _: modelsOn h != [ ]) remoteHosts);
      };

      systemd.services.llama-swap.serviceConfig.EnvironmentFile = [
        config.sops.secrets."llama-swap-env".path
      ];
      sops.secrets."llama-swap-env" = {
        restartUnits = [ "llama-swap.service" ];
      };

      fb.services = [
        {
          name = "llama";
          port = config.services.llama-swap.port;
          gatusHealthcheckEndpoint = "/health";
          category = "ai";
          icon = "mdi:swap-horizontal";
          extraGatusConditions = [
            "[BODY] == OK"
          ];
        }
      ];
    };
}
