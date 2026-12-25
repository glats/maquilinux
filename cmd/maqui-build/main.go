package main

import (
	"encoding/json"
	"fmt"
	"io"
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
		encoder := json.NewEncoder(out)
		encoder.SetIndent("", "  ")
		if err := encoder.Encode(result); err != nil {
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
		encoder := json.NewEncoder(out)
		encoder.SetIndent("", "  ")
		if err := encoder.Encode(specgraph.Analyze(specs)); err != nil {
			fmt.Fprintln(errOut, err)
			return 1
		}
		return 0
	default:
		usage(errOut)
		return 2
	}
}

func usage(w io.Writer) {
	fmt.Fprintf(w, "usage: %s <command>\n\ncommands:\n  inventory [specs-dir]  extract static spec metadata (default: SPECS)\n  graph [specs-dir]      resolve internal BuildRequires graph (default: SPECS)\n  help                   print this usage\n", name)
}
