{ lib, pkgs, ... }:

let
  uxplayDisplayName = "Hannes-PC";
  uxplayDacpFile = "%t/uxplay/uxplay.dacp";
  uxplayMetadataFile = "%t/uxplay/metadata.txt";
  uxplayRemote = pkgs.writeShellScriptBin "uxplay-remote" ''
    set -eu

    command=''${1:?missing command}
    dacp_file="''${XDG_RUNTIME_DIR:?}/uxplay/uxplay.dacp"

    if [ ! -r "$dacp_file" ]; then
      exit 0
    fi

    dacp_id="$(sed -n '1p' "$dacp_file")"
    active_remote="$(sed -n '2p' "$dacp_file")"
    remote="$(
      ${pkgs.avahi}/bin/avahi-browse -rt _dacp._tcp 2>/dev/null |
        ${pkgs.gawk}/bin/awk -v id="$dacp_id" '
          /^= / {
            found = index($0, "iTunes_Ctrl_" id) > 0
            address = ""
            port = ""
          }
          found && /address = / {
            sub(/^.*\[/, "")
            sub(/\].*$/, "")
            if ($0 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) {
              address = $0
            }
          }
          found && /port = / {
            sub(/^.*\[/, "")
            sub(/\].*$/, "")
            port = $0
            if (address != "" && port != "") {
              print address ":" port
              exit
            }
          }
        '
    )"

    if [ -z "$remote" ]; then
      exit 0
    fi

    ${pkgs.curl}/bin/curl --silent --show-error --fail \
      --header "Active-Remote: $active_remote" \
      "http://$remote/ctrl-int/1/$command" >/dev/null
  '';
  uxplayMprisPython = pkgs.python3.withPackages (ps: [
    ps.mpris-server
  ]);
  uxplayMprisScript = pkgs.writeText "uxplay-mpris.py" ''
    import os
    import subprocess
    import threading
    import time

    from mpris_server.adapters import MprisAdapter
    from mpris_server.base import PlayState, dbus_emit_changes
    from mpris_server.enums import Property
    from mpris_server.server import Server


    class UxPlayAdapter(MprisAdapter):
        def __init__(self):
            super().__init__("UxPlay")
            self.state = PlayState.PLAYING
            self.player_interface = None
            self.last_metadata = None
            threading.Thread(target=self._watch_metadata, daemon=True).start()

        def can_control(self):
            return True

        def can_go_next(self):
            return True

        def can_go_previous(self):
            return True

        def can_pause(self):
            return True

        def can_play(self):
            return True

        def can_seek(self):
            return False

        def get_current_position(self):
            return 0

        def get_playstate(self):
            return self.state

        def metadata(self):
            values = {}
            metadata_file = os.path.join(
                os.environ["XDG_RUNTIME_DIR"],
                "uxplay",
                "metadata.txt",
            )
            try:
                with open(metadata_file, encoding="utf-8") as stream:
                    for line in stream:
                        key, separator, value = line.partition(": ")
                        if separator:
                            values[key] = value.rstrip()
            except FileNotFoundError:
                pass

            metadata = {
                "mpris:trackid": "/org/mpris/MediaPlayer2/TrackList/NoTrack",
                "xesam:title": values.get("Title", "UxPlay"),
            }
            if values.get("Artist"):
                metadata["xesam:artist"] = [values["Artist"]]
            if values.get("Album"):
                metadata["xesam:album"] = values["Album"]
            return metadata

        def _watch_metadata(self):
            while True:
                metadata = self.metadata()
                if metadata != self.last_metadata:
                    self.last_metadata = metadata
                    if self.player_interface is not None:
                        dbus_emit_changes(
                            self.player_interface,
                            [Property.Metadata],
                        )
                time.sleep(1)

        def is_mute(self):
            result = subprocess.run(
                ["${pkgs.wireplumber}/bin/wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"],
                capture_output=True,
                text=True,
                check=False,
            )
            return "MUTED" in result.stdout

        def is_playlist(self):
            return False

        def is_repeating(self):
            return False

        def get_volume(self):
            result = subprocess.run(
                ["${pkgs.wireplumber}/bin/wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"],
                capture_output=True,
                text=True,
                check=False,
            )
            try:
                return float(result.stdout.split()[1])
            except (IndexError, ValueError):
                return 0.0

        def _command(self, command):
            return subprocess.run(
                ["${uxplayRemote}/bin/uxplay-remote", command],
                check=False,
            ).returncode == 0

        def _emit_playback_change(self):
            if self.player_interface is not None:
                dbus_emit_changes(
                    self.player_interface,
                    [Property.PlaybackStatus],
                )

        def next(self):
            self._command("nextitem")

        def pause(self):
            if self._command("playpause"):
                self.state = PlayState.PAUSED
                self._emit_playback_change()

        def play(self):
            if self._command("playpause"):
                self.state = PlayState.PLAYING
                self._emit_playback_change()

        def previous(self):
            self._command("previtem")

        def resume(self):
            if self._command("playpause"):
                self.state = PlayState.PLAYING
                self._emit_playback_change()

        def set_mute(self, value):
            subprocess.run(
                [
                    "${pkgs.wireplumber}/bin/wpctl",
                    "set-mute",
                    "@DEFAULT_AUDIO_SINK@",
                    "1" if value else "0",
                ],
                check=False,
            )

        def set_volume(self, value):
            subprocess.run(
                [
                    "${pkgs.wireplumber}/bin/wpctl",
                    "set-volume",
                    "@DEFAULT_AUDIO_SINK@",
                    str(float(value)),
                ],
                check=False,
            )


    adapter = UxPlayAdapter()
    server = Server(name="UxPlay", adapter=adapter)
    adapter.player_interface = server.player
    server.loop()
  '';
in
{
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      disable-user-service-publishing = false;
      publish-addresses = true;
      publish-domain = true;
      publish-workstation = true;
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
    uxplayRemote
  ];

  systemd.user.services.uxplay = {
    description = "UxPlay AirPlay receiver";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    environment.GST_PLUGIN_PATH = "${pkgs.pipewire}/lib/gstreamer-1.0";
    serviceConfig = {
      RuntimeDirectory = "uxplay";
      ExecStart = "${pkgs.uxplay}/bin/uxplay -n ${lib.escapeShellArg uxplayDisplayName} -nh -p -async -vs 0 -as pipewiresink -dacp ${uxplayDacpFile} -md ${uxplayMetadataFile}";
      Restart = "on-failure";
    };
  };

  systemd.user.services.uxplay-mpris = {
    description = "UxPlay MPRIS media controls";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" "uxplay.service" ];
    serviceConfig = {
      ExecStart = "${uxplayMprisPython}/bin/python ${uxplayMprisScript}";
      Restart = "on-failure";
    };
  };
}
