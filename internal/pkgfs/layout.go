// Package pkgfs resolves source package paths across the legacy flat layout
// (SPECS/ plus SOURCES/) and the per-package layout (packages/<source>/).
package pkgfs

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

// Layout identifies which package path contract contains a source package.
type Layout string

const (
	// LayoutLegacy is the flat SPECS/<source>.spec plus SOURCES/ layout.
	LayoutLegacy Layout = "legacy"
	// LayoutPackage is the packages/<source>/<source>.spec layout.
	LayoutPackage Layout = "package"
)

// Package is one source package resolved from a repository root.
type Package struct {
	Source    string `json:"source"`
	SpecPath  string `json:"spec_path"`
	SourceDir string `json:"source_dir"`
	Layout    Layout `json:"layout"`
}

// Find resolves source in root. If both layouts contain the same source,
// Find returns an error so the repository cannot drift between two specs.
func Find(root, source string) (Package, error) {
	if err := validateSource(source); err != nil {
		return Package{}, err
	}

	legacySpec := filepath.Join(root, "SPECS", source+".spec")
	packageDir := filepath.Join(root, "packages", source)
	packageSpec := filepath.Join(packageDir, source+".spec")

	legacy, err := specExists(legacySpec)
	if err != nil {
		return Package{}, err
	}
	current, err := specExists(packageSpec)
	if err != nil {
		return Package{}, err
	}

	switch {
	case current:
		if legacy {
			alias, err := sameFile(legacySpec, packageSpec)
			if err != nil {
				return Package{}, err
			}
			if !alias {
				return Package{}, fmt.Errorf("package %q exists in both layouts: %s and %s", source, legacySpec, packageSpec)
			}
		}
		return Package{
			Source:    source,
			SpecPath:  packageSpec,
			SourceDir: filepath.Join(packageDir, "sources"),
			Layout:    LayoutPackage,
		}, nil
	case legacy:
		return Package{
			Source:    source,
			SpecPath:  legacySpec,
			SourceDir: filepath.Join(root, "SOURCES"),
			Layout:    LayoutLegacy,
		}, nil
	default:
		return Package{}, fmt.Errorf("package %q not found: checked %s and %s", source, legacySpec, packageSpec)
	}
}

// Discover lists source packages in root from both layouts, sorted by source.
// It rejects duplicate source names and package directories without a matching
// <source>.spec file. An empty repository yields a non-nil empty slice.
func Discover(root string) ([]Package, error) {
	packages := make([]Package, 0)
	seen := make(map[string]string)
	add := func(pkg Package) error {
		if prior, ok := seen[pkg.Source]; ok {
			return fmt.Errorf("package %q exists in both layouts: %s and %s", pkg.Source, prior, pkg.SpecPath)
		}
		seen[pkg.Source] = pkg.SpecPath
		packages = append(packages, pkg)
		return nil
	}

	legacyDir := filepath.Join(root, "SPECS")
	packagesDir := filepath.Join(root, "packages")
	legacyEntries, err := os.ReadDir(legacyDir)
	if err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, fmt.Errorf("read %s: %w", legacyDir, err)
	}
	if err == nil {
		for _, entry := range legacyEntries {
			if entry.IsDir() || !strings.HasSuffix(entry.Name(), ".spec") {
				continue
			}
			source := strings.TrimSuffix(entry.Name(), ".spec")
			if err := validateSource(source); err != nil {
				return nil, err
			}
			legacySpec := filepath.Join(legacyDir, entry.Name())
			packageSpec := filepath.Join(packagesDir, source, source+".spec")
			if present, err := specExists(packageSpec); err != nil {
				return nil, err
			} else if present {
				alias, err := sameFile(legacySpec, packageSpec)
				if err != nil {
					return nil, err
				}
				if alias {
					continue
				}
			}
			if err := add(Package{
				Source:    source,
				SpecPath:  legacySpec,
				SourceDir: filepath.Join(root, "SOURCES"),
				Layout:    LayoutLegacy,
			}); err != nil {
				return nil, err
			}
		}
	}

	canonical, err := DiscoverPackages(packagesDir)
	if err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	for _, pkg := range canonical {
		if err := add(pkg); err != nil {
			return nil, err
		}
	}

	sort.Slice(packages, func(i, j int) bool { return packages[i].Source < packages[j].Source })
	return packages, nil
}

// DiscoverPackages reads only the per-package tree in source name order.
func DiscoverPackages(packagesDir string) ([]Package, error) {
	entries, err := os.ReadDir(packagesDir)
	if err != nil {
		return nil, fmt.Errorf("read %s: %w", packagesDir, err)
	}
	packages := make([]Package, 0, len(entries))
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		source := entry.Name()
		if err := validateSource(source); err != nil {
			return nil, err
		}
		packageDir := filepath.Join(packagesDir, source)
		specPath := filepath.Join(packageDir, source+".spec")
		present, err := specExists(specPath)
		if err != nil {
			return nil, err
		}
		if !present {
			return nil, fmt.Errorf("package directory %s is missing %s.spec", packageDir, source)
		}
		packages = append(packages, Package{
			Source:    source,
			SpecPath:  specPath,
			SourceDir: filepath.Join(packageDir, "sources"),
			Layout:    LayoutPackage,
		})
	}
	return packages, nil
}
func validateSource(source string) error {
	if source == "" || source == "." || source == ".." || filepath.Base(source) != source || strings.ContainsAny(source, "/\\\x00") || strings.TrimSpace(source) != source {
		return fmt.Errorf("invalid source package name %q", source)
	}
	return nil
}

func specExists(path string) (bool, error) {
	info, err := os.Stat(path)
	if err == nil {
		if info.IsDir() {
			return false, fmt.Errorf("%s is a directory, expected a spec file", path)
		}
		return true, nil
	}
	if errors.Is(err, os.ErrNotExist) {
		return false, nil
	}
	return false, fmt.Errorf("stat %s: %w", path, err)
}

func sameFile(a, b string) (bool, error) {
	infoA, err := os.Stat(a)
	if err != nil {
		return false, fmt.Errorf("stat %s: %w", a, err)
	}
	infoB, err := os.Stat(b)
	if err != nil {
		return false, fmt.Errorf("stat %s: %w", b, err)
	}
	return os.SameFile(infoA, infoB), nil
}
