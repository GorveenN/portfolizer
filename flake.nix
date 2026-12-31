{
  description = "Portfolizer — Wizualizator Portfela Inwestycyjnego ETF & Obligacje EDO";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};

          appSrc = pkgs.stdenvNoCC.mkDerivation {
            pname = "portfolizer-src";
            version = "1.0.0";
            src = ./.;
            dontBuild = true;
            installPhase = ''
              mkdir -p $out/share/portfolizer
              cp package.json server.js index.html styles.css bundle.js \
                 app.js chartEngine.js financeEngine.js historicalMonthlyData.js \
                 $out/share/portfolizer/
            '';
          };

          portfolizerBin = pkgs.writeShellScriptBin "portfolizer" ''
            set -euo pipefail
            export HOST="''${PORTFOLIZER_HOST:-''${HOST:-127.0.0.1}}"
            export PORT="''${PORTFOLIZER_PORT:-''${PORT:-3000}}"
            exec ${pkgs.nodejs}/bin/node ${appSrc}/share/portfolizer/server.js
          '';
        in
        {
          default = portfolizerBin;
          portfolizer = portfolizerBin;
        });

      devShells = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              nodejs
              cloudflared
            ];
          };
        });

      nixosModules.default = { config, lib, pkgs, ... }:
        let
          cfg = config.services.portfolizer;
          pkg = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        in
        {
          options.services.portfolizer = {
            enable = lib.mkEnableOption "Portfolizer investment portfolio visualizer";

            host = lib.mkOption {
              type = lib.types.str;
              default = "127.0.0.1";
              description = "Adres nasłuchiwania serwera HTTP (domyślnie lokalny pod Cloudflare Tunnel / reverse proxy).";
            };

            port = lib.mkOption {
              type = lib.types.port;
              default = 3000;
              description = "Port HTTP nasłuchiwania usługi Portfolizer.";
            };

            cloudflareTunnelTokenFile = lib.mkOption {
              type = lib.types.nullOr lib.types.path;
              default = null;
              description = "Opcjonalna ścieżka do pliku z tokenem dedykowanego tunelu Cloudflare.";
            };
          };

          config = lib.mkIf cfg.enable {
            systemd.services.portfolizer = {
              description = "Portfolizer — Wizualizator Portfela Inwestycyjnego ETF & EDO";
              wantedBy = [ "multi-user.target" ];
              after = [ "network-online.target" ];
              wants = [ "network-online.target" ];

              environment = {
                PORTFOLIZER_HOST = cfg.host;
                PORTFOLIZER_PORT = toString cfg.port;
              };

              serviceConfig = {
                ExecStart = "${pkg}/bin/portfolizer";
                Restart = "always";
                RestartSec = "5s";

                DynamicUser = true;
                NoNewPrivileges = true;
                PrivateTmp = true;
                ProtectSystem = "strict";
                ProtectHome = true;
              };
            };

            systemd.services.portfolizer-cloudflared = lib.mkIf (cfg.cloudflareTunnelTokenFile != null) {
              description = "Cloudflare Tunnel dla usługi Portfolizer";
              wantedBy = [ "multi-user.target" ];
              after = [ "network-online.target" "portfolizer.service" ];
              wants = [ "network-online.target" ];

              script = ''
                TOKEN="$(tr -d '\r\n ' < "$CREDENTIALS_DIRECTORY/tunnel_token")"
                exec ${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token "$TOKEN"
              '';

              serviceConfig = {
                Restart = "always";
                RestartSec = "5s";
                DynamicUser = true;
                LoadCredential = [ "tunnel_token:${cfg.cloudflareTunnelTokenFile}" ];
                NoNewPrivileges = true;
                PrivateTmp = true;
                ProtectSystem = "strict";
                ProtectHome = true;
              };
            };
          };
        };
    };
}
