{
  description = "Reproducible Nix kernel patch qualification";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      expectedVersion = "7.3.11";
      patches = import ./profiles/xe-dg2-wopcm-7.3/patches.nix;
      base = pkgs.linuxPackages_7_3.kernel;
      profile = {
        boot.kernelPackages = pkgs.linuxPackages_7_3;
        boot.kernelPatches = patches;
      };
      qualification = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          profile
          {
            boot.supportedFilesystems = [ "zfs" ];
            networking.hostId = "01234567";
            system.stateVersion = "26.11";
          }
        ];
      };
      kernelPackages = qualification.config.boot.kernelPackages;
      kernel = assert base.version == expectedVersion; kernelPackages.kernel;
      zfs = assert kernel.version == expectedVersion;
        assert kernelPackages.${pkgs.zfs.kernelModuleAttribute}.version == "2.4.5";
        kernelPackages.${pkgs.zfs.kernelModuleAttribute};
      sourceCheck = assert base.version == expectedVersion;
        pkgs.runCommand "xe-dg2-wopcm-source-check" {
          nativeBuildInputs = [ pkgs.git pkgs.gnutar pkgs.xz ];
        } ''
          tar -xf ${base.src}
          cd linux-*
          ${nixpkgs.lib.concatMapStringsSep "\n" (p: ''
            git apply --check ${p.patch}
            git apply ${p.patch}
          '') patches}
          mkdir -p "$out"
          printf '%s\n' "Exact kernel source patch check passed" > "$out/result"
        '';
    in {
      packages.${system} = {
        inherit kernel zfs sourceCheck;
        kernelModules = kernel.modules;
        kernelDev = kernel.dev;
        default = kernel;
      };
      nixosModules.xe-dg2-wopcm-7_3 = { config, ... }: {
        imports = [ profile ];
        assertions = [
          {
            assertion = config.boot.kernelPackages.kernel.drvPath == kernel.drvPath;
            message = "The selected kernel differs from the qualified DG2 kernel derivation.";
          }
          {
            assertion = config.boot.kernelPackages.${pkgs.zfs.kernelModuleAttribute}.drvPath == zfs.drvPath;
            message = "The selected ZFS module differs from the qualified DG2 ZFS derivation.";
          }
        ];
      };
    };
}
