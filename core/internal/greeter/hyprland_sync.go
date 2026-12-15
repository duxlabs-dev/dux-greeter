package greeter

import (
	"context"
	"fmt"
	"os"
	"path/filepath"

	"github.com/duxlabs-dev/dux-greeter/core/internal/launcher"
)

func syncHyprlandGreeterMonitors(logFunc func(string), sudoPassword string, run func(context.Context, string, ...string) error) error {
	configDir, err := os.UserConfigDir()
	if err != nil {
		return fmt.Errorf("failed to resolve user config directory: %w", err)
	}

	data, err := os.ReadFile(filepath.Join(configDir, "hypr", "dms", "outputs.lua"))
	if os.IsNotExist(err) {
		logFunc("ℹ DMS outputs.lua not found, skipping greeter Hyprland sync")
		return nil
	}
	if err != nil {
		return err
	}

	tmp, err := os.CreateTemp("", "dms-greeter-hypr-outputs-*.lua")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err := tmp.Write(data); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}

	if err := run(context.Background(), sudoPassword, "install", "-D", "-o", "root", "-g", DetectGreeterGroup(), "-m", "0644", tmp.Name(), launcher.HyprlandOutputsPath); err != nil {
		return fmt.Errorf("failed to install %s: %w", launcher.HyprlandOutputsPath, err)
	}
	logFunc("✓ Synced Hyprland greeter monitors to " + launcher.HyprlandOutputsPath)
	return nil
}
