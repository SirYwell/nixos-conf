{
  lib,
  pkgs,
  ...
}:
let
  beatsaber-dll-override = pkgs.writeShellApplication {
    name = "beatsaber-dll-override";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
    ];
    text = ''
            set -euo pipefail

            game_id=620980
            prefixes=(
              "$HOME/.local/share/Steam/steamapps/compatdata/$game_id/pfx"
              "$HOME/.steam/steam/steamapps/compatdata/$game_id/pfx"
              "$HOME/.steam/root/steamapps/compatdata/$game_id/pfx"
            )

            user_reg=""
            for prefix in "''${prefixes[@]}"; do
              if [[ -f "$prefix/user.reg" ]]; then
                user_reg="$prefix/user.reg"
                break
              fi
            done

            if [[ -z "$user_reg" ]]; then
              echo "Beat Saber has not created a Proton prefix yet." >&2
              echo "Start it once from Steam or BSManager, then run this command again." >&2
              exit 1
            fi

            if grep -Fqx '"winhttp"="native,builtin"' "$user_reg"; then
              echo "The winhttp DLL override is already configured in $user_reg."
              exit 0
            fi

            if grep -Fq '[Software\\Wine\\DllOverrides]' "$user_reg"; then
              sed -i '/^\[Software\\\\Wine\\\\DllOverrides\]$/a "winhttp"="native,builtin"' "$user_reg"
            else
              cat >> "$user_reg" <<'EOF'

      [Software\\Wine\\DllOverrides]
      "winhttp"="native,builtin"
      EOF
            fi

            echo "Configured the winhttp DLL override in $user_reg."
    '';
  };
in
{
  programs.steam.enable = true;

  environment.systemPackages = with pkgs; [
    bs-manager
    beatsaber-dll-override
    protontricks
    winetricks
    wineWow64Packages.stable
  ];

  hardware.steam-hardware.enable = true;

  environment.etc."beatsaber/README.txt".text = ''
    Beat Saber modding on NixOS
    ===========================

    1. Start Beat Saber from Steam once, then close it.
    2. Open BSManager and set its Proton folder to the Proton installation
       managed by Steam.
    3. Install a recommended Beat Saber version in BSManager, then install
       mods from its Mods tab.
    4. If mods do not load, run `beatsaber-dll-override` after starting the
       game once.

    BSManager handles downloading versions and installing mods interactively.
    The game and mod files are intentionally not downloaded by Nix.

    For the manual Wine fallback, `wineWow64Packages.stable` and `winetricks`
    are available. The guide's 32-bit prefix commands are:

      export WINEARCH=win32
      export WINEPREFIX=~/.winemods
      wineboot -u
      winetricks dotnet472 d3dcompiler_47
  '';
}
