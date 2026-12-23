{
  nixpkgs.hostPlatform = "aarch64-darwin";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  system.stateVersion = 6;

  # Allow building Linux images on darwin
  nix.linux-builder.enable = true;
}
