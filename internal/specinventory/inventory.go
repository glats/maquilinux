// Package specinventory extracts a static inventory from RPM spec files.
package specinventory

import (
	"bufio"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"

	"maquilinux.org/maqui-build/internal/pkgfs"
)

// Spec is the static metadata extracted from one spec file.
type Spec struct {
	File          string   `json:"file"`
	Name          string   `json:"name"`
	Version       string   `json:"version,omitempty"`
	Release       string   `json:"release,omitempty"`
	Epoch         string   `json:"epoch,omitempty"`
	BuildArch     []string `json:"build_arch"`
	ExclusiveArch []string `json:"exclusive_arch"`
	BuildRequires []string `json:"build_requires"`
	Provides      []string `json:"provides"`
	Subpackages   []string `json:"subpackages"`
	Conditional   bool     `json:"conditional,omitempty"`
}

// Issue is an inventory consistency problem that needs attention before migration.
type Issue struct {
	Kind  string   `json:"kind"`
	Name  string   `json:"name,omitempty"`
	Files []string `json:"files"`
}

func newSpec(file string) Spec {
	return Spec{
		File:          file,
		BuildArch:     []string{},
		ExclusiveArch: []string{},
		BuildRequires: []string{},
		Provides:      []string{},
		Subpackages:   []string{},
	}
}

// ParseFile extracts static metadata from path.
// shortcut: static tag scan; macros and RPM conditions are not evaluated until the Go planner runs rpmspec on a builder.
func ParseFile(path string) (Spec, error) {
	f, err := os.Open(path)
	if err != nil {
		return Spec{}, fmt.Errorf("open spec %s: %w", path, err)
	}
	defer f.Close()

	spec := newSpec(filepath.Base(path))
	section := "preamble"
	var pending string

	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	for scanner.Scan() {
		line := strings.TrimSuffix(scanner.Text(), "\r")
		if pending != "" {
			line = pending + line
		}
		trimmed := strings.TrimRight(line, " \t")
		if strings.HasSuffix(trimmed, "\\") {
			pending = strings.TrimSuffix(trimmed, "\\")
			continue
		}
		pending = ""
		parseLine(&spec, line, &section)
	}
	if err := scanner.Err(); err != nil {
		return Spec{}, fmt.Errorf("read spec %s: %w", path, err)
	}
	if pending != "" {
		parseLine(&spec, pending, &section)
	}
	if spec.Name == "" {
		return spec, fmt.Errorf("parse spec %s: missing Name", path)
	}
	return spec, nil
}

func parseLine(spec *Spec, line string, section *string) {
	trimmed := strings.TrimSpace(line)
	if trimmed == "" || strings.HasPrefix(trimmed, "#") {
		return
	}
	if strings.HasPrefix(trimmed, "%if") || strings.HasPrefix(trimmed, "%elif") {
		spec.Conditional = true
	}
	if strings.HasPrefix(trimmed, "%package") {
		if subpackage := packageName(trimmed, spec.Name); subpackage != "" {
			spec.Subpackages = append(spec.Subpackages, subpackage)
		}
		*section = "package"
		return
	}
	if isSectionStart(trimmed) {
		*section = "other"
		return
	}
	if *section == "other" {
		return
	}

	tag, value, ok := strings.Cut(trimmed, ":")
	if !ok {
		return
	}
	tag = strings.TrimSpace(tag)
	value = strings.TrimSpace(value)
	switch tag {
	case "Name":
		spec.Name = value
	case "Version":
		spec.Version = value
	case "Release":
		spec.Release = value
	case "Epoch":
		spec.Epoch = value
	case "BuildArch":
		spec.BuildArch = append(spec.BuildArch, strings.Fields(value)...)
	case "ExclusiveArch":
		spec.ExclusiveArch = append(spec.ExclusiveArch, strings.Fields(value)...)
	case "BuildRequires":
		spec.BuildRequires = append(spec.BuildRequires, requirements(value)...)
	case "Provides":
		spec.Provides = append(spec.Provides, requirements(value)...)
	}
}

func isSectionStart(line string) bool {
	for _, prefix := range []string{
		"%description", "%prep", "%build", "%install", "%check",
		"%files", "%changelog", "%pre", "%post", "%preun", "%postun",
	} {
		if strings.HasPrefix(line, prefix) {
			return true
		}
	}
	return false
}

func packageName(line, baseName string) string {
	fields := strings.Fields(strings.TrimPrefix(line, "%package"))
	if len(fields) == 0 {
		return ""
	}
	if fields[0] == "-n" {
		if len(fields) > 1 {
			return fields[1]
		}
		return ""
	}
	return baseName + "-" + fields[0]
}

func requirements(value string) []string {
	tokens := strings.Fields(strings.ReplaceAll(value, ",", " "))
	result := make([]string, 0, len(tokens))
	for i := 0; i < len(tokens); i++ {
		if isOperator(tokens[i]) && len(result) > 0 {
			result[len(result)-1] += " " + tokens[i]
			if i+1 < len(tokens) {
				i++
				result[len(result)-1] += " " + tokens[i]
			}
			continue
		}
		result = append(result, tokens[i])
	}
	return result
}

func isOperator(token string) bool {
	switch token {
	case "=", "==", ">=", "<=", ">", "<", "!=":
		return true
	default:
		return false
	}
}

// Audit reports duplicate package names and spec files whose basename does not
// match their Name tag. Results are sorted for stable JSON output.
func Audit(specs []Spec) []Issue {
	issues := make([]Issue, 0)
	byName := make(map[string][]string)
	for _, spec := range specs {
		byName[spec.Name] = append(byName[spec.Name], spec.File)
		if spec.File != spec.Name+".spec" {
			issues = append(issues, Issue{
				Kind:  "file-name-mismatch",
				Name:  spec.Name,
				Files: []string{spec.File},
			})
		}
	}
	for name, files := range byName {
		if len(files) < 2 {
			continue
		}
		sorted := append([]string(nil), files...)
		sort.Strings(sorted)
		issues = append(issues, Issue{Kind: "duplicate-name", Name: name, Files: sorted})
	}
	sort.Slice(issues, func(i, j int) bool {
		if issues[i].Name != issues[j].Name {
			return issues[i].Name < issues[j].Name
		}
		if issues[i].Kind != issues[j].Kind {
			return issues[i].Kind < issues[j].Kind
		}
		return issues[i].Files[0] < issues[j].Files[0]
	})
	return issues
}

// ScanDir scans a packages tree or an explicit flat spec directory.
func ScanDir(dir string) ([]Spec, error) {
	if filepath.Base(filepath.Clean(dir)) == "packages" {
		packages, err := pkgfs.DiscoverPackages(dir)
		if err != nil {
			return nil, err
		}
		paths := make([]string, 0, len(packages))
		for _, pkg := range packages {
			paths = append(paths, pkg.SpecPath)
		}
		return parsePaths(paths)
	}
	entries, err := os.ReadDir(dir)
	if err != nil {
		return nil, fmt.Errorf("read spec directory %s: %w", dir, err)
	}
	paths := make([]string, 0, len(entries))
	for _, entry := range entries {
		if entry.IsDir() || filepath.Ext(entry.Name()) != ".spec" {
			continue
		}
		paths = append(paths, filepath.Join(dir, entry.Name()))
	}
	return parsePaths(paths)
}

func parsePaths(paths []string) ([]Spec, error) {
	specs := make([]Spec, 0, len(paths))
	for _, path := range paths {
		spec, err := ParseFile(path)
		if err != nil {
			return nil, err
		}
		specs = append(specs, spec)
	}
	return specs, nil
}
