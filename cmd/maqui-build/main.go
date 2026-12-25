package main

import (
	"encoding/json"
	"fmt"
	"io"
	"maquilinux.org/maqui-build/internal/pkgfs"
	"maquilinux.org/maqui-build/internal/specgraph"
	"maquilinux.org/maqui-build/internal/specinventory"
	"os"
)

const name = "maqui-build"

func main() {
	os.Exit(run(os.Args[1:], os.Stdout, os.Stderr))
}

func run(args []string, out, errOut io.Writer) int {
	if len(args) == 0 {
		usage(errOut)
		return 2
	}
	switch args[0] {
	case "help":
		usage(out)
		return 0
	case "inventory":
		if len(args) > 2 {
			usage(errOut)
			return 2
		}
		dir := "SPECS"
		if len(args) == 2 {
			dir = args[1]
		}
		specs, err := specinventory.ScanDir(dir)
		if err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		result := struct {
			Directory string                `json:"directory"`
			Count     int                   `json:"count"`
			Specs     []specinventory.Spec  `json:"specs"`
			Issues    []specinventory.Issue `json:"issues"`
		}{dir, len(specs), specs, specinventory.Audit(specs)}
		if err := writeJSON(out, result); err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		return 0
	case "graph":
		if len(args) > 2 {
			usage(errOut)
			return 2
		}
		dir := "SPECS"
		if len(args) == 2 {
			dir = args[1]
		}
		specs, err := specinventory.ScanDir(dir)
		if err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		if err := writeJSON(out, specgraph.Analyze(specs)); err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		return 0
	case "locate":
		if len(args) < 2 || len(args) > 3 {
			usage(errOut)
			return 2
		}
		root := "."
		if len(args) == 3 {
			root = args[2]
		}
		pkg, err := pkgfs.Find(root, args[1])
		if err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		if err := writeJSON(out, pkg); err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		return 0
	case "packages":
		if len(args) > 2 {
			usage(errOut)
			return 2
		}
		root := "."
		if len(args) == 2 {
			root = args[1]
		}
		packages, err := pkgfs.Discover(root)
		if err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		result := struct {
			Root     string          `json:"root"`
			Count    int             `json:"count"`
			Packages []pkgfs.Package `json:"packages"`
		}{root, len(packages), packages}
		if err := writeJSON(out, result); err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		return 0
	default:
		usage(errOut)
		return 2
	}
}

func writeJSON(w io.Writer, value any) error {
	encoder := json.NewEncoder(w)
	encoder.SetIndent("", "  ")
	return encoder.Encode(value)
}

func usage(w io.Writer) {
	fmt.Fprintf(w, "usage: %s <command>\n\ncommands:\n  inventory [specs-dir]    extract static spec metadata (default: SPECS)\n  graph [specs-dir]        resolve internal BuildRequires graph (default: SPECS)\n  locate <source> [root]   resolve one package spec and source directory\n  packages [root]          list packages across legacy and package layouts\n  help                     print this usage\n", name)
}
