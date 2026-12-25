package specgraph

import (
	"reflect"
	"testing"

	"maquilinux.org/maqui-build/internal/specinventory"
)

func TestAnalyze(t *testing.T) {
	tests := []struct {
		name  string
		specs []specinventory.Spec
		want  Graph
	}{
		{
			name: "providers and subpackages",
			specs: []specinventory.Spec{
				{File: "lib.spec", Name: "lib", Provides: []string{"pkgconfig(lib) = 1.0"}, Subpackages: []string{"lib-devel"}},
				{File: "app.spec", Name: "app", BuildRequires: []string{"pkgconfig(lib) >= 1.0", "lib-devel"}},
				{File: "tool.spec", Name: "tool"},
			},
			want: Graph{
				Nodes: []string{"app", "lib", "tool"},
				Edges: []Edge{
					{From: "app", To: "lib", Requirement: "lib-devel"},
					{From: "app", To: "lib", Requirement: "pkgconfig(lib)"},
				},
				Missing: []Missing{},
				Ready:   []string{"lib", "tool"},
				Cycles:  [][]string{},
			},
		},
		{
			name: "missing and cycle",
			specs: []specinventory.Spec{
				{File: "a.spec", Name: "a", BuildRequires: []string{"b", "missing >= 1"}},
				{File: "b.spec", Name: "b", BuildRequires: []string{"a"}},
			},
			want: Graph{
				Nodes: []string{"a", "b"},
				Edges: []Edge{
					{From: "a", To: "b", Requirement: "b"},
					{From: "b", To: "a", Requirement: "a"},
				},
				Missing: []Missing{{From: "a", Requirement: "missing"}},
				Ready:   []string{},
				Cycles:  [][]string{{"a", "b"}},
			},
		},
		{
			name:  "rpmlib internal ignored",
			specs: []specinventory.Spec{{File: "base.spec", Name: "base", BuildRequires: []string{"rpmlib(CompressedFileNames) <= 3.0.4-1"}}},
			want: Graph{
				Nodes:   []string{"base"},
				Edges:   []Edge{},
				Missing: []Missing{},
				Ready:   []string{"base"},
				Cycles:  [][]string{},
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := Analyze(tt.specs); !reflect.DeepEqual(got, tt.want) {
				t.Fatalf("Analyze mismatch\ngot:  %#v\nwant: %#v", got, tt.want)
			}
		})
	}
}
