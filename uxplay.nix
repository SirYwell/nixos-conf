{ lib, pkgs, ... }:

let
  uxplayDisplayName = "Hannes-PC";
in
{
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    publish = {
      enable = true;
      addresses = true;
      workstation = true;
      userServices = true;
      domain = true;
    };
  };

  networking.firewall.allowedTCPPorts = [
    7000
    7001
    7100
  ];
  networking.firewall.allowedUDPPorts = [
    6000
    6001
    7011
  ];

  environment.systemPackages = [
    pkgs.uxplay
  ];

  systemd.user.services.uxplay = {
    description = "UxPlay AirPlay receiver";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    environment.GST_PLUGIN_PATH = "${pkgs.pipewire}/lib/gstreamer-1.0";
    serviceConfig = {
      ExecStart = "${pkgs.uxplay}/bin/uxplay -n ${lib.escapeShellArg uxplayDisplayName} -nh -p -async -vs 0 -as pipewiresink";
      Restart = "on-failure";
    };
  };
}
