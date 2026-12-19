{
  crane,
  fenix,
  ...
}:
{
  perSystem =
    {
      pkgs,
      lib,
      system,
      ...
    }:
    let
      toolchain = fenix.packages.${system}.stable.withComponents [
        "cargo"
        "rustc"
        "rust-std"
        "rustfmt"
      ];
      craneLib = (crane.mkLib pkgs).overrideToolchain toolchain;
      root = ../.;

      args = {
        src = lib.fileset.toSource {
          inherit root;
          fileset = lib.fileset.unions [
            (craneLib.fileset.commonCargoSources root)
            (lib.fileset.fileFilter (file: file.hasExt "plist" || file.hasExt "ron") root)
            ../rift.default.toml
          ];
        };
        strictDeps = true;
        cargoExtraArgs = "--locked --package rift-wm --bin rift --bin rift-cli";
        doCheck = false;

        nativeBuildInputs = [ ];
        buildInputs = [ ];
      };

      cargoArtifacts = craneLib.buildDepsOnly args;

      build = craneLib.buildPackage (
        args
        // {
          inherit cargoArtifacts;
          postInstall = ''
            install -Dm644 rift.default.toml $out/share/rift/rift.default.toml
          '';
          meta = {
            description = "A tiling and scrolling window manager for macOS";
            homepage = "https://github.com/acsandmann/rift";
            license = lib.licenses.asl20;
            platforms = [
              "aarch64-darwin"
            ];
            mainProgram = "rift";
          };
        }
      );

      rift-bin = pkgs.stdenv.mkDerivation {
        pname = "rift-bin";
        version = "0.9.2";
        src = builtins.fetchTarball {
          url = "https://github.com/acsandmann/rift/releases/download/v0.9.2/rift-universal-macos-0.9.2.tar.gz";
          sha256 = "1g0n6f3fdz1qb9535vhb5i8wrd60bb2h82hb4c8yybni8gph23l7";
        };
        phases = [ "installPhase" ];
        installPhase = ''
          install -Dm755 -t $out/bin $src/rift $src/rift-cli
          install -Dm644 $src/rift.default.toml $out/share/rift/rift.default.toml
        '';
        meta = {
          description = "Upstream signed macOS release binaries for Rift";
          homepage = "https://github.com/acsandmann/rift";
          license = lib.licenses.asl20;
          platforms = [ "aarch64-darwin" ];
          mainProgram = "rift";
        };
      };
    in
    {
      checks.rift = build;
      checks.rift-tests = craneLib.cargoTest (
        args
        // {
          inherit cargoArtifacts;
          doCheck = true;
          cargoExtraArgs = "--locked --workspace";
        }
      );

      packages.rift = build;
      packages.rift-bin = rift-bin;
      packages.default = build;

      devshells.default = {
        packages = [
          toolchain
        ];
        commands = [
          {
            help = "";
            name = "hot";
            command = ''${pkgs.watchexec}/bin/watchexec -e rs,toml,lock,plist -w src -w crates -w assets -w build.rs -w Cargo.toml -w Cargo.lock -w rift.default.toml -r -- ${toolchain}/bin/cargo run --package rift-wm --bin rift -- "$@"'';
          }
        ];
      };
    };
}
