package specinventory

import (
	"os"
	"path/filepath"
	"reflect"
	"testing"
)

func writeSpec(t *testing.T, name, body string) string {
	t.Helper()
	dir := t.TempDir()
	path := filepath.Join(dir, name)
	if err := os.WriteFile(path, []byte(body), 0o644); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestParseFile(t *testing.T) {
	tests := []struct {
		name string
		body string
		want Spec
	}{
		{
			name: "basic spec metadata",
			body: "Name: bash\nVersion: 5.3\nRelease: 4.m264%{?dist}\n" +
				"BuildArch: noarch\n" +
				"BuildRequires: gcc make, pkgconf >= 1.8\n" +
				"Provides: /bin/sh\n" +
				"%package devel\nSummary: Development\nProvides: bash-devel\n" +
				"%description\nBuildRequires: ignored-after-description\n",
			want: Spec{
				Name:          "bash",
				Version:       "5.3",
				Release:       "4.m264%{?dist}",
				BuildArch:     []string{"noarch"},
				ExclusiveArch: []string{},
				BuildRequires: []string{"gcc", "make", "pkgconf >= 1.8"},
				Provides:      []string{"/bin/sh", "bash-devel"},
				Subpackages:   []string{"bash-devel"},
			},
		},
		{
			name: "conditionals and continuation",
			body: "Name: demo\nVersion: 1\nRelease: 1\n" +
				"%ifarch x86_64\nBuildRequires: first, \\\n" +
				"  second\n%endif\nExclusiveArch: x86_64 noarch\n",
			want: Spec{
				Name:          "demo",
				Version:       "1",
				Release:       "1",
				BuildArch:     []string{},
				ExclusiveArch: []string{"x86_64", "noarch"},
				BuildRequires: []string{"first", "second"},
				Provides:      []string{},
				Subpackages:   []string{},
				Conditional:   true,
			},
		},
		{
			name: "named subpackage",
			body: "Name: demo\nVersion: 1\n%package -n demo-libs\n%description -n demo-libs\n",
			want: Spec{
				Name:          "demo",
				Version:       "1",
				Subpackages:   []string{"demo-libs"},
				BuildArch:     []string{},
				ExclusiveArch: []string{},
				BuildRequires: []string{},
				Provides:      []string{},
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			path := writeSpec(t, "demo.spec", tt.body)
			got, err := ParseFile(path)
			if err != nil {
				t.Fatalf("ParseFile: %v", err)
			}
			got.File = ""
			want := tt.want
			want.File = ""
			if !reflect.DeepEqual(got, want) {
				t.Fatalf("ParseFile mismatch\ngot:  %#v\nwant: %#v", got, want)
			}
		})
	}
}

func TestParseFileMissingName(t *testing.T) {
	path := writeSpec(t, "broken.spec", "Version: 1\n")
	if _, err := ParseFile(path); err == nil {
		t.Fatal("ParseFile succeeded without Name")
	}
}

func TestScanDir(t *testing.T) {
	dir := t.TempDir()
	for name, body := range map[string]string{
		"b.spec":  "Name: b\n",
		"a.spec":  "Name: a\n",
		"note.md": "not a spec\n",
	} {
		if err := os.WriteFile(filepath.Join(dir, name), []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	got, err := ScanDir(dir)
	if err != nil {
		t.Fatalf("ScanDir: %v", err)
	}
	if len(got) != 2 || got[0].Name != "a" || got[1].Name != "b" {
		t.Fatalf("ScanDir got %#v", got)
	}
}

func TestAudit(t *testing.T) {
	tests := []struct {
		name  string
		specs []Spec
		want  []Issue
	}{
		{
			name:  "clean inventory",
			specs: []Spec{{File: "a.spec", Name: "a"}},
			want:  []Issue{},
		},
		{
			name: "duplicate and mismatch",
			specs: []Spec{
				{File: "b.spec", Name: "dup"},
				{File: "wrong.spec", Name: "right"},
				{File: "c.spec", Name: "dup"},
			},
			want: []Issue{
				{Kind: "duplicate-name", Name: "dup", Files: []string{"b.spec", "c.spec"}},
				{Kind: "file-name-mismatch", Name: "dup", Files: []string{"b.spec"}},
				{Kind: "file-name-mismatch", Name: "dup", Files: []string{"c.spec"}},
				{Kind: "file-name-mismatch", Name: "right", Files: []string{"wrong.spec"}},
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := Audit(tt.specs); !reflect.DeepEqual(got, tt.want) {
				t.Fatalf("Audit mismatch\ngot:  %#v\nwant: %#v", got, tt.want)
			}
		})
	}
}
