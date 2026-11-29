package launcher

import (
	"maps"
	"testing"
)

func TestParseSyncedEnv(t *testing.T) {
	t.Parallel()

	got := ParseSyncedEnv([]string{
		"XKB_DEFAULT_LAYOUT=us,de(nodeadkeys)",
		"  XKB_DEFAULT_OPTIONS = grp:alt_shift_toggle,caps:escape  ",
		"LANG=sr_RS.UTF-8@latin",
		"LC_TIME=de_DE.UTF-8",
		"LANGUAGE=de:en",
		"# XKB_DEFAULT_VARIANT=dvorak",
		"LC_ALL=C",
		"LD_PRELOAD=/tmp/evil.so",
		"PATH=/tmp",
		"LC_=x",
		"XKB_DEFAULT_MODEL=$(reboot)",
		"XKB_DEFAULT_RULES=",
		"no assignment",
	})
	want := map[string]string{
		"XKB_DEFAULT_LAYOUT":  "us,de(nodeadkeys)",
		"XKB_DEFAULT_OPTIONS": "grp:alt_shift_toggle,caps:escape",
		"LANG":                "sr_RS.UTF-8@latin",
		"LC_TIME":             "de_DE.UTF-8",
		"LANGUAGE":            "de:en",
	}
	if !maps.Equal(got, want) {
		t.Fatalf("ParseSyncedEnv = %v, want %v", got, want)
	}
}
