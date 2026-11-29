package greeter

import (
	"context"
	"fmt"
	"maps"
	"os"
	"path/filepath"
	"strings"

	"github.com/duxlabs-dev/dux-greeter/core/internal/launcher"
	"github.com/duxlabs-dev/dux-greeter/core/internal/privesc"
)

func syncGreeterEnvironment(compositor, homeDir, cacheDir string, logFunc func(string), sudoPassword string) error {
	env := collectGreeterEnvironment(compositor, homeDir, os.Environ(), os.ReadFile)
	target := filepath.Join(cacheDir, launcher.SyncedEnvFile)
	if len(env) == 0 {
		if _, err := os.Stat(target); os.IsNotExist(err) {
			return nil
		}
		return privesc.Run(context.Background(), sudoPassword, "rm", "-f", target)
	}

	temp, err := os.CreateTemp("", "dms-greeter-env-*")
	if err != nil {
		return err
	}
	defer os.Remove(temp.Name())
	if _, err := temp.WriteString(launcher.FormatSyncedEnv(env)); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}

	if err := privesc.Run(context.Background(), sudoPassword, "install", "-o", "root", "-g", DetectGreeterGroup(), "-m", "0644", temp.Name(), target); err != nil {
		return fmt.Errorf("failed to install %s: %w", target, err)
	}
	logFunc("✓ Synced keyboard layout and locale")
	return nil
}

func collectGreeterEnvironment(compositor, homeDir string, environ []string, readFile func(string) ([]byte, error)) map[string]string {
	env := launcher.ParseSyncedEnv(environ)
	if strings.ToLower(compositor) != "labwc" {
		return env
	}
	for _, path := range labwcEnvironmentPaths(homeDir, environ) {
		content, err := readFile(path)
		if err != nil {
			continue
		}
		maps.Copy(env, launcher.ParseSyncedEnv(strings.Split(string(content), "\n")))
		return env
	}
	return env
}

func labwcEnvironmentPaths(homeDir string, environ []string) []string {
	configHome := filepath.Join(homeDir, ".config")
	configDirs := "/etc/xdg"
	for _, entry := range environ {
		key, value, _ := strings.Cut(entry, "=")
		if value == "" {
			continue
		}
		switch key {
		case "XDG_CONFIG_HOME":
			configHome = value
		case "XDG_CONFIG_DIRS":
			configDirs = value
		}
	}

	paths := []string{filepath.Join(configHome, "labwc", "environment")}
	for dir := range strings.SplitSeq(configDirs, ":") {
		if dir == "" {
			continue
		}
		paths = append(paths, filepath.Join(dir, "labwc", "environment"))
	}
	return paths
}
