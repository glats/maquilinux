module maquilinux.org/maqui-build

go 1.26

// RPM build trees can contain upstream Go modules and root-only files.
ignore (
	./BUILD
	./BUILDROOT
)
