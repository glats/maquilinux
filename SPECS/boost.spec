Name:           boost
Version:        1.87.0
Release:        1.m264%{?dist}
Summary:        Free peer-reviewed portable C++ source libraries
License:        BSL-1.0
URL:            https://www.boost.org/
Source0:        https://archives.boost.io/release/%{version}/source/boost_%{version//./_}.tar.bz2
BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  bzip2-devel
BuildRequires:  zlib-devel
BuildRequires:  xz-devel
BuildRequires:  zstd-devel
BuildRequires:  python3-devel
BuildRequires:  icu-devel
%description
Boost provides free peer-reviewed portable C++ source libraries. The emphasis
is on libraries that work well with the C++ Standard Library.
%package devel
Summary:        Development files for boost
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description devel
Development files for boost including headers.
%package python3
Summary:        Python3 bindings for boost
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       python3
%description python3
Python3 bindings for boost.
%package atomic
Summary:        Boost.Atomic library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description atomic
Boost.Atomic library for atomic operations.
%package chrono
Summary:        Boost.Chrono library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description chrono
Boost.Chrono library for time utilities.
%package container
Summary:        Boost.Container library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description container
Boost.Container library for STL containers.
%package context
Summary:        Boost.Context library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description context
Boost.Context library for context switching.
%package contract
Summary:        Boost.Contract library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description contract
Boost.Contract library for contract programming.
%package coroutine
Summary:        Boost.Coroutine library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description coroutine
Boost.Coroutine library for coroutines.
%package date-time
Summary:        Boost.Date_Time library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description date-time
Boost.Date_Time library for date and time operations.
%package fiber
Summary:        Boost.Fiber library
Requires:       %{name}%{?_ISA} = %{version}-%{release}
%description fiber
Boost.Fiber library for user-space threads.
%package filesystem
Summary:        Boost.Filesystem library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description filesystem
Boost.Filesystem library for portable filesystem operations.
%package graph
Summary:        Boost.Graph library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description graph
Boost.Graph library for graph algorithms.
%package iostreams
Summary:        Boost.IOStreams library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description iostreams
Boost.IOStreams library for extended stream operations.
%package locale
Summary:        Boost.Locale library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description locale
Boost.Locale library for localization support.
%package log
Summary:        Boost.Log library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description log
Boost.Log library for logging.
%package math
Summary:        Boost.Math library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description math
Boost.Math library for mathematical functions.
%package program-options
Summary:        Boost.Program_options library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description program-options
Boost.Program_options library for command line parsing.
%package random
Summary:        Boost.Random library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description random
Boost.Random library for random number generation.
%package regex
Summary:        Boost.Regex library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description regex
Boost.Regex library for regular expressions.
%package serialization
Summary:        Boost.Serialization library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description serialization
Boost.Serialization library for serialization.
%package system
Summary:        Boost.System library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description system
Boost.System library for error codes.
%package thread
Summary:        Boost.Thread library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description thread
Boost.Thread library for threading.
%package timer
Summary:        Boost.Timer library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description timer
Boost.Timer library for timing.
%package type-erasure
Summary:        Boost.TypeErasure library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description type-erasure
Boost.TypeErasure library for type erasure.
%package wave
Summary:        Boost.Wave library
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description wave
Boost.Wave library for C++ preprocessor.
%prep
%autosetup -p1 -n boost_%{version//./_}
%build
./bootstrap.sh --with-toolset=gcc --with-icu --with-python=python3 --prefix=%{_prefix} --libdir=%{_libdir}
./b2 -j%{_smp_mflags} toolset=gcc variant=release link=shared threading=multi runtime-link=shared --layout=system \
    --prefix=%{_prefix} --libdir=%{_libdir} \
    -sBZIP2_INCLUDE=%{_includedir} -sBZIP2_LIBPATH=%{_libdir} \
    -sZLIB_INCLUDE=%{_includedir} -sZLIB_LIBPATH=%{_libdir} \
    -sLZMA_INCLUDE=%{_includedir} -sLZMA_LIBPATH=%{_libdir} \
    -sZSTD_INCLUDE=%{_includedir} -sZSTD_LIBPATH=%{_libdir} \
    -sICU_PATH=%{_prefix} \
    -sPYTHON_PATH=%{_prefix} \
    -sPYTHON_VERSION=%{python3_version} \
    stage
%install
./b2 install --prefix=%{buildroot}%{_prefix} --libdir=%{buildroot}%{_libdir} \
    toolset=gcc variant=release link=shared threading=multi runtime-link=shared --layout=system
%files
%license LICENSE_1_0.txt
%doc README.md
%{_libdir}/libboost_*.so.*
%files devel
%{_includedir}/boost
%{_libdir}/libboost_*.so
%{_libdir}/cmake
%files python3
%{_libdir}/libboost_python*.so.*
%files atomic
%{_libdir}/libboost_atomic.so.*
%files chrono
%{_libdir}/libboost_chrono.so.*
%files container
%{_libdir}/libboost_container.so.*
%files context
%{_libdir}/libboost_context.so.*
%files contract
%{_libdir}/libboost_contract.so.*
%files coroutine
%{_libdir}/libboost_coroutine.so.*
%files date-time
%{_libdir}/libboost_date_time.so.*
%files fiber
%{_libdir}/libboost_fiber.so.*
%files filesystem
%{_libdir}/libboost_filesystem.so.*
%files graph
%{_libdir}/libboost_graph.so.*
%files iostreams
%{_libdir}/libboost_iostreams.so.*
%files locale
%{_libdir}/libboost_locale.so.*
%files log
%{_libdir}/libboost_log.so.*
%files math
%{_libdir}/libboost_math*.so.*
%files program-options
%{_libdir}/libboost_program_options.so.*
%files random
%{_libdir}/libboost_random.so.*
%files regex
%{_libdir}/libboost_regex.so.*
%files serialization
%{_libdir}/libboost_serialization.so.*
%files system
%{_libdir}/libboost_system.so.*
%files thread
%{_libdir}/libboost_thread.so.*
%files timer
%{_libdir}/libboost_timer.so.*
%files type-erasure
%{_libdir}/libboost_type_erasure.so.*
%files wave
%{_libdir}/libboost_wave.so.*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.87.0-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}