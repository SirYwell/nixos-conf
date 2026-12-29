{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-master,
      nixos-hardware,
      nixpkgs-xr,
      nix-darwin,
      ...
    }:
    let
      discordOverlay = final: _prev: {
        discord = (import nixpkgs-master {
          system = final.stdenv.hostPlatform.system;
          config.allowUnfree = true;
        }).discord;
      };
    in
    {
      nixosConfigurations.tower = nixpkgs.lib.nixosSystem {
        modules = [
          {
            nixpkgs.overlays = [ discordOverlay ];
          }
          ./tower.nix
          ./configuration.nix
          ./shells.nix
          ./neovim.nix
          ./desktop.nix
          ./uxplay.nix
          ./gaming.nix
          ./vr.nix
          ./beatsaber.nix
          nixpkgs-xr.nixosModules.nixpkgs-xr
          ./rtx2070super.nix
          ./dev.nix
        ];
      };
      nixosConfigurations.notebook = nixpkgs.lib.nixosSystem {
        modules = [
          nixos-hardware.nixosModules.framework-amd-ai-300-series
          ./notebook.nix
          ./configuration.nix
          ./shells.nix
          ./neovim.nix
          ./desktop.nix
          ./dev.nix
        ];
      };
      darwinConfigurations.macbook = nix-darwin.lib.darwinSystem {
        modules = [
          ./darwin.nix
          ./shells.nix
          ./neovim.nix
        ];
      };
    };
}
