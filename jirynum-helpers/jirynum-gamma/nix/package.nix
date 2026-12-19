# jirynum-gamma built from this checkout
{ pkgs, lib ? pkgs.lib }:

pkgs.rustPlatform.buildRustPackage {
  pname = "jirynum-gamma";
  version = (lib.importTOML ../Cargo.toml).package.version;

  src = lib.fileset.toSource {
    root = ./..;
    fileset = lib.fileset.unions [ ../Cargo.toml ../Cargo.lock ../src ../protocols ../assets ../LICENSE ];
  };
  cargoLock.lockFile = ../Cargo.lock;

  postInstall = ''
    install -Dm644 assets/org.jirynum.Gamma.service $out/share/dbus-1/services/org.jirynum.Gamma.service
    substituteInPlace $out/share/dbus-1/services/org.jirynum.Gamma.service --replace-fail @out@ $out
  '';

  meta = {
    description = "Display temperature, brightness and gamma over D-Bus on Wayland";
    homepage = "https://github.com/ilyamiro/serpantinum-gamma";
    license = lib.licenses.agpl3Plus;
    mainProgram = "jirynum-gamma";
    platforms = lib.platforms.linux;
  };
}
