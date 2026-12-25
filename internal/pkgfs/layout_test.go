package pkgfs

import (
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func writeFile(t *testing.T, path string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte("Name: demo\n"), 0o644); err != nil {
		t.Fatal(err)
	}
}

func TestFind(t *testing.T) {
	tests := []struct {
		name    string
		setup   func(t *testing.T, root string) error
		source  string
		want    Package
		wantErr string
	}{
		{
			name: "legacy layout",
			setup: func(t *testing.T, root string) error {
				writeFile(t, filepath.Join(root, "SPECS", "bash.spec"))
				return nil
			},
			source: "bash",
			want: Package{
				Source:    "bash",
				SpecPath:  "SPECS/bash.spec",
				SourceDir: "SOURCES",
				Layout:    LayoutLegacy,
			},
		},
		{
			name: "package layout",
			setup: func(t *testing.T, root string) error {
				writeFile(t, filepath.Join(root, "packages", "bash", "bash.spec"))
				return nil
			},
			source: "bash",
			want: Package{
				Source:    "bash",
				SpecPath:  "packages/bash/bash.spec",
				SourceDir: "packages/bash/sources",
				Layout:    LayoutPackage,
			},
		},
		{
			name: "legacy symlink alias of package layout",
			setup: func(t *testing.T, root string) error {
				writeFile(t, filepath.Join(root, "packages", "bash", "bash.spec"))
				if err := os.MkdirAll(filepath.Join(root, "SPECS"), 0o755); err != nil {
					return err
				}
				return os.Symlink("../packages/bash/bash.spec", filepath.Join(root, "SPECS", "bash.spec"))
			},
			source: "bash",
			want: Package{
				Source:    "bash",
				SpecPath:  "packages/bash/bash.spec",
				SourceDir: "packages/bash/sources",
				Layout:    LayoutPackage,
			},
		},
		{
			name: "both layouts are rejected",
			setup: func(t *testing.T, root string) error {
				writeFile(t, filepath.Join(root, "SPECS", "bash.spec"))
				writeFile(t, filepath.Join(root, "packages", "bash", "bash.spec"))
				return nil
			},
			source:  "bash",
			wantErr: "exists in both layouts",
		},
		{
			name:    "missing package",
			setup:   func(t *testing.T, root string) error { return nil },
			source:  "bash",
			wantErr: "not found",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			root := t.TempDir()
			if err := tt.setup(t, root); err != nil {
				t.Fatal(err)
			}
			got, err := Find(root, tt.source)
			if tt.wantErr != "" {
				if err == nil || !strings.Contains(err.Error(), tt.wantErr) {
					t.Fatalf("Find error = %v, want containing %q", err, tt.wantErr)
				}
				return
			}
			if err != nil {
				t.Fatalf("Find: %v", err)
			}
			got.SpecPath = relativeToRoot(t, root, got.SpecPath)
			got.SourceDir = relativeToRoot(t, root, got.SourceDir)
			if !reflect.DeepEqual(got, tt.want) {
				t.Fatalf("Find mismatch\ngot:  %#v\nwant: %#v", got, tt.want)
			}
		})
	}
}

func TestFindRejectsInvalidSource(t *testing.T) {
	for _, source := range []string{"", ".", "..", "a/b", "a\\b", "..\\escape"} {
		t.Run(source, func(t *testing.T) {
			if _, err := Find(t.TempDir(), source); err == nil {
				t.Fatalf("Find accepted invalid source %q", source)
			}
		})
	}
}

func TestDiscoverMixedLayouts(t *testing.T) {
	root := t.TempDir()
	writeFile(t, filepath.Join(root, "SPECS", "b.spec"))
	writeFile(t, filepath.Join(root, "SPECS", "a.spec"))
	writeFile(t, filepath.Join(root, "SPECS", "notes.md"))
	writeFile(t, filepath.Join(root, "packages", "c", "c.spec"))
	writeFile(t, filepath.Join(root, "packages", "README.md"))

	got, err := Discover(root)
	if err != nil {
		t.Fatalf("Discover: %v", err)
	}
	want := []Package{
		{Source: "a", SpecPath: "SPECS/a.spec", SourceDir: "SOURCES", Layout: LayoutLegacy},
		{Source: "b", SpecPath: "SPECS/b.spec", SourceDir: "SOURCES", Layout: LayoutLegacy},
		{Source: "c", SpecPath: "packages/c/c.spec", SourceDir: "packages/c/sources", Layout: LayoutPackage},
	}
	for i := range got {
		got[i].SpecPath = relativeToRoot(t, root, got[i].SpecPath)
		got[i].SourceDir = relativeToRoot(t, root, got[i].SourceDir)
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Discover mismatch\ngot:  %#v\nwant: %#v", got, want)
	}
}

func TestDiscoverSkipsLegacySymlinkAlias(t *testing.T) {
	root := t.TempDir()
	writeFile(t, filepath.Join(root, "packages", "demo", "demo.spec"))
	if err := os.MkdirAll(filepath.Join(root, "SPECS"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink("../packages/demo/demo.spec", filepath.Join(root, "SPECS", "demo.spec")); err != nil {
		t.Fatal(err)
	}

	got, err := Discover(root)
	if err != nil {
		t.Fatalf("Discover: %v", err)
	}
	want := []Package{
		{Source: "demo", SpecPath: "packages/demo/demo.spec", SourceDir: "packages/demo/sources", Layout: LayoutPackage},
	}
	for i := range got {
		got[i].SpecPath = relativeToRoot(t, root, got[i].SpecPath)
		got[i].SourceDir = relativeToRoot(t, root, got[i].SourceDir)
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Discover mismatch\ngot:  %#v\nwant: %#v", got, want)
	}
}

func TestDiscoverEmpty(t *testing.T) {
	got, err := Discover(t.TempDir())
	if err != nil {
		t.Fatalf("Discover: %v", err)
	}
	if got == nil || len(got) != 0 {
		t.Fatalf("Discover = %#v, want non-nil empty slice", got)
	}
}

func TestDiscoverErrors(t *testing.T) {
	tests := []struct {
		name    string
		setup   func(t *testing.T, root string)
		wantErr string
	}{
		{
			name: "duplicate source across layouts",
			setup: func(t *testing.T, root string) {
				writeFile(t, filepath.Join(root, "SPECS", "demo.spec"))
				writeFile(t, filepath.Join(root, "packages", "demo", "demo.spec"))
			},
			wantErr: "exists in both layouts",
		},
		{
			name: "package directory without matching spec",
			setup: func(t *testing.T, root string) {
				if err := os.MkdirAll(filepath.Join(root, "packages", "broken"), 0o755); err != nil {
					t.Fatal(err)
				}
			},
			wantErr: "missing broken.spec",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			root := t.TempDir()
			tt.setup(t, root)
			if _, err := Discover(root); err == nil || !strings.Contains(err.Error(), tt.wantErr) {
				t.Fatalf("Discover error = %v, want containing %q", err, tt.wantErr)
			}
		})
	}
}

func relativeToRoot(t *testing.T, root, path string) string {
	t.Helper()
	rel, err := filepath.Rel(root, path)
	if err != nil {
		t.Fatal(err)
	}
	return rel
}
