# jirynum-core built from this checkout
{ pkgs, lib ? pkgs.lib }:

pkgs.rustPlatform.buildRustPackage {
  pname = "jirynum-core";
  version = (lib.importTOML ../Cargo.toml).package.version;

  src = lib.fileset.toSource {
    root = ./..;
    fileset = lib.fileset.unions [ ../Cargo.toml ../Cargo.lock ../src ../assets ../LICENSE ];
  };
  cargoLock.lockFile = ../Cargo.lock;
  buildInputs = [ pkgs.sqlite ];

  postInstall = ''
    install -Dm644 assets/org.jirynum.Core.service $out/share/dbus-1/services/org.jirynum.Core.service
    substituteInPlace $out/share/dbus-1/services/org.jirynum.Core.service --replace-fail @out@ $out
  '';

  meta = {
    description = "A core of services for Jirynum shell in Rust";
    homepage = "https://github.com/ilyamiro/serpantinum-core";
    license = lib.licenses.agpl3Plus;
    mainProgram = "jirynum-core";
    platforms = lib.platforms.linux;
  };
}
