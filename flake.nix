{
  description = "Aider development environment with configurable OLLAMA integration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        
        # Configuration options
        defaultModel = "gemma3:27b";
        ollamaHost = "172.29.192.1"; # this is my OLLAMA host for WSL
        ollamaPort = "11434";
        
        # Helper scripts
        checkOllama = pkgs.writeShellScriptBin "check-ollama" ''
          HOST=''${1:-${ollamaHost}}
          PORT=''${2:-${ollamaPort}}
          
          echo "Checking OLLAMA connection at $HOST:$PORT..."
          
          if curl -s "http://$HOST:$PORT/api/tags" >/dev/null 2>&1; then
            echo "✅ OLLAMA is running at http://$HOST:$PORT"
            echo ""
            echo "Available models:"
            curl -s "http://$HOST:$PORT/api/tags" | ${pkgs.jq}/bin/jq -r '.models[]?.name // "No models found"' 2>/dev/null || echo "Could not parse model list"
          else
            echo "❌ OLLAMA not accessible at http://$HOST:$PORT"
            echo ""
            echo "To start OLLAMA:"
            echo "  ollama serve"
            echo ""
            echo "To pull the default model:"
            echo "  ollama pull ${defaultModel}"
          fi
        '';
        
        pullModel = pkgs.writeShellScriptBin "pull-model" ''
          MODEL=''${1:-${defaultModel}}
          
          if ! command -v ollama >/dev/null 2>&1; then
            echo "❌ OLLAMA not found. Please install OLLAMA first."
            echo "Visit: https://ollama.ai/"
            exit 1
          fi
          
          echo "Pulling model: $MODEL"
          ollama pull "$MODEL"
        '';
        
        # Create a script that runs Aider with proper configuration
        aiderApp = pkgs.writeShellScriptBin "aider" ''
          # Set environment variables
          export OLLAMA_API_BASE="http://${ollamaHost}:${ollamaPort}"
          
          echo "🚀 Starting Aider with Ollama configuration:"
          echo "  API Base: http://${ollamaHost}:${ollamaPort}"
          echo "  Model: ollama_chat/${defaultModel}"
          echo ""
          
          exec ${pkgs.aider-chat}/bin/aider --model ollama_chat/${defaultModel} "$@"
        '';
        
      in
      {
        # Runnable application
        apps.default = {
          type = "app";
          program = "${aiderApp}/bin/aider";
        };
        
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Node.js and package managers
            nodejs_20
            yarn
            pnpm

            # Python
            python3
            python3Packages.pip

            # Aider
            aider-chat

            # Git
            git

            # Development tools
            curl
            jq
            
            # Helper scripts
            checkOllama
            pullModel
          ];

          shellHook = ''
            # Create alias for aider with configured model
            alias aider='aider --model ollama_chat/${defaultModel}'
            
            echo "🚀 Aider development environment loaded!"
            echo ""
            echo "Available tools:"
            echo "  - Node.js $(node --version)"
            echo "  - npm $(npm --version)"
            echo "  - Python $(python --version)"
            echo "  - Aider (configured with ${defaultModel})"
            echo ""
            echo "Helper commands:"
            echo "  check-ollama [host] [port]           - Check OLLAMA connection and models"
            echo "  pull-model [model]                   - Pull OLLAMA model (default: ${defaultModel})"
            echo ""
            echo "Quick setup:"
            echo "  1. check-ollama                      # Verify OLLAMA is running"
            echo "  2. pull-model                        # Pull default model (${defaultModel})"
            echo "  3. aider                             # Start Aider (works anywhere!)"
            echo ""
            echo "Usage (available anywhere in this shell):"
            echo "  aider                                # Start Aider with configured model"
            echo "  aider file1.py file2.js              # Start with specific files"
            echo "  cd /any/directory && aider           # Use in any directory"
            echo ""
            echo "Environment is configured with:"
            echo "  Model: ollama_chat/${defaultModel}"
            echo "  Host: ${ollamaHost}:${ollamaPort}"
            echo ""
          '';

          # Environment variables for Aider
          env = {
            NODE_ENV = "development";
            
            # OLLAMA settings
            OLLAMA_API_BASE = "http://${ollamaHost}:${ollamaPort}";
            OLLAMA_HOST = "${ollamaHost}:${ollamaPort}";
          };
        };
      });
}
