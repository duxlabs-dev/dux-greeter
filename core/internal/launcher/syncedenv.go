package launcher

import (
	"os"
	"regexp"
	"slices"
	"strings"
)

const SyncedEnvFile = "greeter.env"

var (
	syncedEnvLocaleKey = regexp.MustCompile(`^LC_[A-Z]+$`)
	syncedEnvValue     = regexp.MustCompile(`^[A-Za-z0-9_.,:@()+ -]{1,256}$`)
)

func syncedEnvKey(key string) bool {
	switch key {
	case "LANG", "LANGUAGE",
		"XKB_DEFAULT_RULES", "XKB_DEFAULT_MODEL", "XKB_DEFAULT_LAYOUT", "XKB_DEFAULT_VARIANT", "XKB_DEFAULT_OPTIONS":
		return true
	case "LC_ALL":
		return false
	}
	return syncedEnvLocaleKey.MatchString(key)
}

func ParseSyncedEnv(entries []string) map[string]string {
	env := make(map[string]string)
	for _, entry := range entries {
		key, value, found := strings.Cut(strings.TrimSpace(entry), "=")
		if !found {
			continue
		}
		key, value = strings.TrimSpace(key), strings.TrimSpace(value)
		if !syncedEnvKey(key) || !syncedEnvValue.MatchString(value) {
			continue
		}
		env[key] = value
	}
	return env
}

func FormatSyncedEnv(env map[string]string) string {
	keys := make([]string, 0, len(env))
	for key := range env {
		keys = append(keys, key)
	}
	slices.Sort(keys)

	var builder strings.Builder
	for _, key := range keys {
		builder.WriteString(key + "=" + env[key] + "\n")
	}
	return builder.String()
}

func applySyncedEnv(path string) {
	content, err := os.ReadFile(path)
	if err != nil {
		return
	}
	for key, value := range ParseSyncedEnv(strings.Split(string(content), "\n")) {
		os.Setenv(key, value)
	}
}
