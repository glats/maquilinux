// Package specgraph derives internal build dependency edges from the spec inventory.
package specgraph

import (
	"sort"
	"strings"

	"maquilinux.org/maqui-build/internal/specinventory"
)

// Edge points from a package to a provider of one of its BuildRequires.
type Edge struct {
	From        string `json:"from"`
	To          string `json:"to"`
	Requirement string `json:"requirement"`
}

// Missing is a BuildRequires entry with no provider in the inventory.
type Missing struct {
	From        string `json:"from"`
	Requirement string `json:"requirement"`
}

// Graph is the internal dependency graph derived from the spec inventory.
type Graph struct {
	Nodes   []string   `json:"nodes"`
	Edges   []Edge     `json:"edges"`
	Missing []Missing  `json:"missing"`
	Ready   []string   `json:"ready"`
	Cycles  [][]string `json:"cycles"`
}

// Analyze resolves BuildRequires against package names, Provides and subpackages.
func Analyze(specs []specinventory.Spec) Graph {
	providerSet := make(map[string]map[string]bool)
	for _, spec := range specs {
		addProvider(providerSet, spec.Name, spec.Name)
		for _, provide := range spec.Provides {
			addProvider(providerSet, requirementName(provide), spec.Name)
		}
		for _, subpackage := range spec.Subpackages {
			addProvider(providerSet, subpackage, spec.Name)
		}
	}

	nodes := make([]string, 0, len(specs))
	seen := make(map[string]bool)
	for _, spec := range specs {
		if !seen[spec.Name] {
			seen[spec.Name] = true
			nodes = append(nodes, spec.Name)
		}
	}
	sort.Strings(nodes)

	edgeSet := make(map[Edge]bool)
	missingSet := make(map[Missing]bool)
	missingByNode := make(map[string]bool)
	adj := make(map[string]map[string]bool)
	for _, spec := range specs {
		for _, requirement := range spec.BuildRequires {
			name := requirementName(requirement)
			if name == "" || strings.HasPrefix(name, "rpmlib(") {
				continue
			}
			providers := providerList(providerSet[name])
			if len(providers) == 0 {
				missingSet[Missing{From: spec.Name, Requirement: name}] = true
				missingByNode[spec.Name] = true
				continue
			}
			for _, provider := range providers {
				edgeSet[Edge{From: spec.Name, To: provider, Requirement: name}] = true
				if adj[spec.Name] == nil {
					adj[spec.Name] = make(map[string]bool)
				}
				adj[spec.Name][provider] = true
			}
		}
	}

	edges := make([]Edge, 0, len(edgeSet))
	for edge := range edgeSet {
		edges = append(edges, edge)
	}
	sort.Slice(edges, func(i, j int) bool {
		if edges[i].From != edges[j].From {
			return edges[i].From < edges[j].From
		}
		if edges[i].To != edges[j].To {
			return edges[i].To < edges[j].To
		}
		return edges[i].Requirement < edges[j].Requirement
	})

	missing := make([]Missing, 0, len(missingSet))
	for item := range missingSet {
		missing = append(missing, item)
	}
	sort.Slice(missing, func(i, j int) bool {
		if missing[i].From != missing[j].From {
			return missing[i].From < missing[j].From
		}
		return missing[i].Requirement < missing[j].Requirement
	})

	ready := make([]string, 0)
	for _, node := range nodes {
		if len(adj[node]) == 0 && !missingByNode[node] {
			ready = append(ready, node)
		}
	}

	return Graph{
		Nodes:   nodes,
		Edges:   edges,
		Missing: missing,
		Ready:   ready,
		Cycles:  findCycles(nodes, adj),
	}
}

func addProvider(providerSet map[string]map[string]bool, provider, packageName string) {
	if provider == "" {
		return
	}
	if providerSet[provider] == nil {
		providerSet[provider] = make(map[string]bool)
	}
	providerSet[provider][packageName] = true
}

func providerList(set map[string]bool) []string {
	if len(set) == 0 {
		return nil
	}
	list := make([]string, 0, len(set))
	for provider := range set {
		list = append(list, provider)
	}
	sort.Strings(list)
	return list
}

func requirementName(requirement string) string {
	fields := strings.Fields(requirement)
	if len(fields) == 0 {
		return ""
	}
	return fields[0]
}

func findCycles(nodes []string, adj map[string]map[string]bool) [][]string {
	const (
		white = 0
		gray  = 1
		black = 2
	)
	state := make(map[string]int)
	index := make(map[string]int)
	stack := make([]string, 0)
	cycles := make([][]string, 0)
	var visit func(string)
	visit = func(node string) {
		state[node] = gray
		index[node] = len(stack)
		stack = append(stack, node)
		for _, dependency := range providerList(adj[node]) {
			switch state[dependency] {
			case white:
				visit(dependency)
			case gray:
				cycles = append(cycles, append([]string(nil), stack[index[dependency]:]...))
			}
		}
		stack = stack[:len(stack)-1]
		delete(index, node)
		state[node] = black
	}
	for _, node := range nodes {
		if state[node] == white {
			visit(node)
		}
	}
	return cycles
}
