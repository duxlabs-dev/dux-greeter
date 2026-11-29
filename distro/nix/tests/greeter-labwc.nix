{
  self,
  pkgs,
  ...
}:
let
  syncedEnv = pkgs.writeTextDir "greeter.env" ''
    XKB_DEFAULT_LAYOUT=de
    LANG=de_DE.UTF-8
    LD_PRELOAD=/tmp/not-allowed.so
  '';

  sessionProbe = pkgs.writeShellScript "session-probe" ''
    tr '\0' '\n' < /proc/$LABWC_PID/environ > /tmp/session-env.tmp
    mv /tmp/session-env.tmp /tmp/session-env
  '';
in
pkgs.testers.runNixOSTest {
  name = "dms-greeter-labwc";

  nodes.machine = {
    imports = [
      self.nixosModules.dank-greeter
    ];

    users.groups.greeter = { };
    users.users.greeter = {
      isSystemUser = true;
      group = "greeter";
      shell = pkgs.bash;
    };
    # y and z swap on the German layout, so this only types correctly once the greeter uses it.
    users.users.alice = {
      isNormalUser = true;
      password = "zyzy";
    };

    services.greetd.settings.default_session.user = "greeter";
    programs.labwc.enable = true;
    programs.dms-greeter = {
      enable = true;
      compositor.name = "labwc";
      configFiles = [ "${syncedEnv}/greeter.env" ];
    };

    environment.systemPackages = [ pkgs.foot ];
    environment.etc."xdg/labwc/autostart".text = ''
      touch /tmp/system-autostart-ran
    '';

    systemd.tmpfiles.rules = [
      "d /var/lib/dms-greeter/.local 0750 greeter greeter -"
      "d /var/lib/dms-greeter/.local/state 0750 greeter greeter -"
      "f+ /var/lib/dms-greeter/.local/state/memory.json 0644 greeter greeter - {\"lastSuccessfulUser\":\"alice\"}"
      "d /home/alice/.config 0755 alice users -"
      "d /home/alice/.config/labwc 0755 alice users -"
      "L+ /home/alice/.config/labwc/autostart - - - - ${sessionProbe}"
    ];

    i18n.defaultLocale = "en_US.UTF-8";
    i18n.supportedLocales = [
      "en_US.UTF-8/UTF-8"
      "de_DE.UTF-8/UTF-8"
    ];

    hardware.graphics.enable = true;
    environment.variables.WLR_RENDERER = "pixman";
    virtualisation.memorySize = 2048;
    virtualisation.qemu.options = [
      "-vga none"
      "-device virtio-gpu-pci"
    ];

    system.stateVersion = "25.11";
  };

  testScript = ''
    machine.wait_for_unit("greetd.service")
    machine.wait_until_succeeds("journalctl -b --no-pager | grep -q 'Configuration Loaded'", timeout=180)
    machine.sleep(10)

    labwc = machine.succeed("tr '\\0' ' ' < /proc/$(pgrep -u greeter -x labwc)/cmdline")
    t.assertIn("--config-dir", labwc)
    t.assertIn("--session env -u DISPLAY", labwc)

    ui_env = machine.succeed("tr '\\0' '\\n' < /proc/$(pgrep -u greeter -f ' qs -p ' | tail -n 1)/environ").splitlines()
    t.assertIn("XKB_DEFAULT_LAYOUT=de", ui_env)
    t.assertIn("LANG=de_DE.UTF-8", ui_env)
    t.assertFalse([entry for entry in ui_env if entry.startswith(("LD_PRELOAD=", "DISPLAY="))])

    machine.fail("test -e /tmp/system-autostart-ran")
    machine.fail("journalctl -b --no-pager | grep -q Xwayland")

    machine.send_key("meta_l-ret")
    machine.sleep(5)
    machine.fail("pgrep -u greeter foot")

    machine.send_chars("yzyz\n")
    machine.wait_for_file("/tmp/session-env", timeout=120)
    session_env = machine.succeed("cat /tmp/session-env").splitlines()
    t.assertEqual([entry for entry in session_env if entry.startswith("XDG_SESSION_TYPE=")], ["XDG_SESSION_TYPE=wayland"])
    t.assertIn("LANG=en_US.UTF-8", session_env)
    t.assertFalse([entry for entry in session_env if entry.startswith("XKB_DEFAULT_LAYOUT=")])
  '';
}
