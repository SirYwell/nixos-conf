{
  config,
  pkgs,
  ...
}:
let
  jdks = {
    jdk21 = pkgs.jdk21;
    jdk25 = pkgs.jdk25;
  };

  jdkEnv = pkgs.runCommand "jdk-env" { } ''
    mkdir -p $out/jdks

    ln -s ${jdks.jdk21}/lib/openjdk $out/jdks/jdk21
    ln -s ${jdks.jdk25}/lib/openjdk $out/jdks/jdk25
  '';
in
{
  # Make /run/current-system/sw/jdks available
  environment.pathsToLink = [
    "/jdks"
  ];

  environment.systemPackages = [
    jdkEnv

    # Default JDK used to launch Gradle and other Java applications
    pkgs.jdk25

    # Gradle
    pkgs.gradle
  ];

  # Make JDKs discoverable by Gradle's Java toolchain detection
  system.activationScripts.jdkSymlinks.text = ''
    mkdir -p /opt
    chmod 755 /opt

    ln -sfnT /run/current-system/sw/jdks /opt/java
  '';
}
