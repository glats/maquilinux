%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           bash-completion
Version:        2.11
Release:        2.m264%{?dist}
Summary:        Programmable completion for the bash shell
License:        GPL-2.0-or-later
URL:            https://github.com/scop/bash-completion
Source0:        https://github.com/scop/bash-completion/releases/download/%{version}/bash-completion-%{version}.tar.xz

BuildRequires:  pkgconf

%description
bash-completion provides programmable completion for the bash shell.

%prep
%setup -q -n bash-completion-%{version}

%build
./configure --prefix=%{_prefix} --sysconfdir=%{_sysconfdir}
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{_datadir}/bash-completion/completions/{makepkg,insmod,rmmod}

%files
%license COPYING
%doc AUTHORS CHANGES
%dir %{_datadir}/bash-completion
%dir %{_datadir}/bash-completion/completions
%dir %{_datadir}/bash-completion/helpers
%{_datadir}/bash-completion/bash_completion
%{_datadir}/bash-completion/completions/*
%{_datadir}/bash-completion/helpers/*
%{_datadir}/cmake/bash-completion/
%{_datadir}/pkgconfig/bash-completion.pc
%config(noreplace) %{_sysconfdir}/profile.d/bash_completion.sh

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.11-2.m264
- Leave insmod and rmmod completions in kmod

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.11-1.m264
- Initial package for Maqui Linux 26.4