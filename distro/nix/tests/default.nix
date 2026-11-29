{
  self,
  pkgs,
  ...
}:
rec {
  all = pkgs.symlinkJoin {
    name = "dms-greeter-nixos-tests";
    paths = [
      greeter-niri-module
      greeter-labwc
    ];
  };

  greeter-niri-module = import ./greeter-niri-module.nix { inherit self pkgs; };
  greeter-labwc = import ./greeter-labwc.nix { inherit self pkgs; };
}
