let
  flake = builtins.getFlake (toString ../.);
  nixpkgs = flake.inputs.nixpkgs;
  system = "x86_64-linux";
  pkgs = import nixpkgs { inherit system; };
  module = flake.nixosModules.xe-dg2-wopcm-7_3;
  fakeZfs = pkgs.runCommand "unqualified-zfs-module" { version = "2.4.5"; } "mkdir -p $out";
  check = extra:
    let
      evaluated = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          module
          { networking.hostId = "01234567"; system.stateVersion = "26.11"; }
          extra
        ];
      };
      assertion = nixpkgs.lib.findFirst
        (a: a.message == "The selected ZFS module differs from the qualified DG2 ZFS derivation.")
        (throw "Missing ZFS identity assertion")
        evaluated.config.assertions;
    in assertion.assertion;
in
assert check { boot.supportedFilesystems = [ "zfs" ]; };
assert !(check {
  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.modulePackage = fakeZfs;
});
assert check {
  boot.supportedFilesystems = [ ];
  boot.zfs.modulePackage = fakeZfs;
};
true
