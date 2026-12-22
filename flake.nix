{
  description = "DMS Greeter";

  nixConfig = {
    extra-substituters = [ "https://nix-cache.duxlabs.dev" ];
    extra-trusted-public-keys = [ "dux-1:lrBykuzHKu9F6WsCbK83C9/uOrfqUY1kflRZtrUcMF0=" ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    dank-qml-common = {
      url = "github:duxlabs-dev/dux-qml-common";
      flake = false;
    };
    dux-qt-runtime = {
      url = "github:duxlabs-dev/dux-qt-runtime";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      dank-qml-common,
      dux-qt-runtime,
      ...
    }:
    let
      goModVersion =
        let
          content = builtins.readFile ./core/go.mod;
          lines = builtins.filter builtins.isString (builtins.split "\n" content);
          goLines = builtins.filter (l: builtins.match "go [0-9]+\\..*" l != null) lines;
          matched =
            if goLines != [ ] then builtins.match "go ([0-9]+)\\.([0-9]+).*" (builtins.head goLines) else null;
        in
        if matched != null then
          {
            major = builtins.elemAt matched 0;
            minor = builtins.elemAt matched 1;
          }
        else
          {
            major = "1";
            minor = "26";
          };
      goForPkgs = pkgs: pkgs.${"go_${goModVersion.major}_${goModVersion.minor}"};

      forEachSystem =
        fn:
        nixpkgs.lib.genAttrs [ "aarch64-linux" "x86_64-linux" ] (
          system: fn system nixpkgs.legacyPackages.${system}
        );

      duxQtRuntimeFor = pkgs: (dux-qt-runtime.overlays.default pkgs pkgs).dux-qt-runtime;

      mkQmlImportPath =
        pkgs: qmlPkgs:
        pkgs.lib.concatStringsSep ":" (map (o: "${o}/${pkgs.qt6.qtbase.qtQmlPrefix}") qmlPkgs);

      mkQtPluginPath =
        pkgs: qtPkgs:
        pkgs.lib.concatStringsSep ":" (map (o: "${o}/${pkgs.qt6.qtbase.qtPluginPrefix}") qtPkgs);

      mkModuleWithGreeterPkgs =
        modulePath:
        args@{ pkgs, ... }:
        {
          imports = [
            (import modulePath (args // { greeterPkgs = buildGreeterPkgs pkgs; }))
          ];
        };

      mkDmsGreeter =
        pkgs:
        pkgs.lib.makeOverridable (
          {
            duxQtRuntime ? duxQtRuntimeFor pkgs,
          }:
          let
            version = "2.2.1";
            qtPackages = with pkgs.kdePackages; [
              qtdeclarative
              qtsvg
            ];
          in
          (pkgs.buildGoModule.override { go = goForPkgs pkgs; }) {
            inherit version;
            pname = "dms-greeter";
            src = ./.;
            modRoot = "core";
            vendorHash = "sha256-YgXUo4JoqZObO2+aY4UuVCSGk6Q3HSwW+BK5khUu/jo=";

            subPackages = [ "cmd/dms-greeter" ];

            tags = [
              "withshell"
              "withqtruntime"
            ];

            # embed the runtime library the same way make qtruntime does; buildGoModule copies preBuild
            # into the vendor derivation, which would make the vendorHash build depend on dux-qt-runtime
            preConfigure = ''
              install -Dm644 ${duxQtRuntime}/lib/libdux-qt-runtime.so.0 core/internal/qtruntimeembed/lib/libdux-qt-runtime.so.0
              sha256sum core/internal/qtruntimeembed/lib/libdux-qt-runtime.so.0 | cut -c1-16 > core/internal/qtruntimeembed/lib/.dankrev
            '';

            # Mirror `make -C core sync-shell`: bake the quickshell UI into
            # the binary, minus dev-only files. The flake src excludes
            # submodule content, so the DCommon symlink is replaced with
            # the pinned dank-qml-common input.
            postPatch = ''
              rm -rf core/internal/shellembed/dist
              cp -r quickshell core/internal/shellembed/dist
              rm -f core/internal/shellembed/dist/DCommon
              cp -r ${dank-qml-common}/DCommon core/internal/shellembed/dist/DCommon
              chmod -R u+w core/internal/shellembed/dist/DCommon
              rm -rf core/internal/shellembed/dist/scripts \
                core/internal/shellembed/dist/.claude
              rm -f core/internal/shellembed/dist/.qmlls.ini \
                core/internal/shellembed/dist/translations/extract_translations.py \
                core/internal/shellembed/dist/translations/en.json \
                core/internal/shellembed/dist/translations/template.json
            '';

            ldflags = [
              "-s"
              "-w"
              "-X main.Version=${version}"
              "-X main.Commit=${self.shortRev or self.dirtyShortRev or "dirty"}"
            ];

            nativeBuildInputs = with pkgs; [
              installShellFiles
              makeWrapper
            ];

            postInstall = ''
              installShellCompletion --cmd dms-greeter \
                --bash <($out/bin/dms-greeter completion bash) \
                --fish <($out/bin/dms-greeter completion fish) \
                --zsh <($out/bin/dms-greeter completion zsh)

              wrapProgram $out/bin/dms-greeter \
                --prefix NIXPKGS_QT6_QML_IMPORT_PATH : "${mkQmlImportPath pkgs qtPackages}" \
                --prefix QT_PLUGIN_PATH : "${mkQtPluginPath pkgs qtPackages}"
            '';

            meta = {
              description = "greetd login screen with the Dux Shell aesthetic";
              homepage = "https://github.com/duxlabs-dev/dux-greeter";
              license = pkgs.lib.licenses.mit;
              mainProgram = "dms-greeter";
              platforms = pkgs.lib.platforms.linux;
            };
          }
        ) { };

      buildGreeterPkgs = pkgs: {
        dms-greeter = mkDmsGreeter pkgs;
        dux-qt-runtime = duxQtRuntimeFor pkgs;
        dux-qt-base = duxQtRuntimeFor pkgs;
      };
    in
    {
      packages = forEachSystem (
        system: pkgs: {
          dms-greeter = mkDmsGreeter pkgs;
          default = self.packages.${system}.dms-greeter;
        }
      );

      lib = { inherit mkDmsGreeter buildGreeterPkgs; };

      nixosModules.dank-greeter = mkModuleWithGreeterPkgs ./distro/nix/greeter.nix;

      nixosModules.default = self.nixosModules.dank-greeter;

      devShells = forEachSystem (
        system: pkgs: {
          default = pkgs.mkShell {
            GOTOOLCHAIN = "auto";

            buildInputs = with pkgs; [
              (goForPkgs pkgs)
              gopls
              delve
              go-tools
              gnumake

              quickshell

              prek
              uv
              python3

              nixd
              nil
            ];

            shellHook = ''
              touch quickshell/.qmlls.ini 2>/dev/null
              if [ ! -f .git/hooks/pre-commit ]; then prek install; fi
            '';
          };
        }
      );

      nixosTests = nixpkgs.lib.genAttrs [ "aarch64-linux" "x86_64-linux" ] (
        system:
        import ./distro/nix/tests {
          inherit self;
          pkgs = nixpkgs.legacyPackages.${system};
        }
      );
    };
}
