package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"maquilinux.org/maqui-build/internal/specgraph"
	"maquilinux.org/maqui-build/internal/specinventory"
)

func TestSpecCommands(t *testing.T) {
	t.Chdir(t.TempDir())
	for path, content := range map[string]string{
		"packages/app/app.spec":            "Name: app\nBuildRequires: lib\n",
		"packages/lib/lib.spec":            "Name: lib\n",
		"packages/lib/sources/unused.spec": "not a package",
		"flat/demo.spec":                   "Name: demo\nBuildRequires: dep\n",
		"flat/dep.spec":                    "Name: dep\n",
	} {
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	for _, tt := range []struct {
		name string
		args []string
		dir  string
		from string
		to   string
	}{
		{"default", nil, "packages", "app", "lib"},
		{"explicit tree", []string{"./packages/"}, "./packages/", "app", "lib"},
		{"flat", []string{"flat"}, "flat", "demo", "dep"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			query := func(command string, result any) {
				t.Helper()
				var out, stderr bytes.Buffer
				if code := run(append([]string{command}, tt.args...), &out, &stderr); code != 0 {
					t.Fatalf("%s exited %d: %s", command, code, stderr.String())
				}
				if err := json.Unmarshal(out.Bytes(), result); err != nil {
					t.Fatal(err)
				}
			}
			var inventory struct {
				Directory string
				Specs     []specinventory.Spec
			}
			query("inventory", &inventory)
			if inventory.Directory != tt.dir || len(inventory.Specs) != 2 || inventory.Specs[0].File != tt.from+".spec" {
				t.Fatalf("unexpected inventory: %+v", inventory)
			}
			var graph specgraph.Graph
			query("graph", &graph)
			if len(graph.Edges) != 1 || graph.Edges[0].From != tt.from || graph.Edges[0].To != tt.to {
				t.Fatalf("unexpected graph: %+v", graph)
			}
		})
	}
}

func TestInventoryMissingSpec(t *testing.T) {
	t.Chdir(t.TempDir())
	if err := os.MkdirAll("packages/demo", 0o755); err != nil {
		t.Fatal(err)
	}
	var out, stderr bytes.Buffer
	if code := run([]string{"inventory"}, &out, &stderr); code != 1 || out.Len() != 0 || !bytes.Contains(stderr.Bytes(), []byte("demo.spec")) {
		t.Fatalf("exit %d, stdout %q, stderr %q", code, out.String(), stderr.String())
	}
}
