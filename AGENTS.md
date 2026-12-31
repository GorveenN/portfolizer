# Portfolizer — Reguły Projektu i Wdrożeń (Hetzner NixOS)

## 1. Środowisko i automatyczne wdrażanie (Zero-Password Deploy)
- Kod źródłowy aplikacji znajduje się w `/home/gor/portfolio` (remote: `git@github.com:GorveenN/portfolizer.git`, gałąź `main`).
- Publiczny adres aplikacji: `https://portfolio.gorveenn.uk` (przez wspólny Cloudflare Tunnel Hetznera na lokalny port `127.0.0.1:3000`, bez Cloudflare Access).
- Konfiguracja serwera NixOS znajduje się w `/home/gor/nixos-configuration` (remote: `git@github.com:GorveenN/nixos-configuration.git`, gałąź `master`).
- Użytkownik `gor` posiada uprawnienia `NOPASSWD` w `sudo` dla `/run/current-system/sw/bin/nixos-rebuild` oraz `/run/current-system/sw/bin/systemctl`.
- Po każdej zmianie w kodzie frontendu (`app.js`, `chartEngine.js`, `financeEngine.js`, `historicalMonthlyData.js`):
  1. Przebuduj paczkę frontendową:
     ```bash
     node build_bundle.js
     ```
  2. Zatwierdź i wypchnij zmiany w `/home/gor/portfolio` do `origin main`.
  3. Zaktualizuj flake w konfiguracji NixOS i przeładuj usługę:
     ```bash
     cd /home/gor/nixos-configuration && \
       nix flake update portfolizer && \
       nix build .#nixosConfigurations.hetzner.config.system.build.toplevel --no-link && \
       sudo /run/current-system/sw/bin/nixos-rebuild switch --flake .#hetzner && \
       git add flake.lock && \
       git commit -m "chore: bump portfolizer" && \
       git push origin master
     ```
  4. Zweryfikuj działanie usługi (`curl -sI http://127.0.0.1:3000` oraz `sudo /run/current-system/sw/bin/systemctl status portfolizer.service --no-pager`).
