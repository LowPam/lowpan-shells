# LowPan Shells — receita do Fedora para o Magic Lamp Reloaded com o patch do LowPan (PLANEJAMENTO §23 F3, 2026-11-27).
# Mesmo código e mesmo patch do PKGBUILD ao lado. Quem compila é o install/distro/fedora.sh (pkg_compilar): clona o
# git abaixo, gera o .tar.gz, copia o patch e passa a versão (--define "lowpan_versao …") pelo comando abaixo.
#lowpan-git: https://github.com/koryboc/kwin-effects-yet-another-magic-lamp-reloaded.git
#lowpan-describe: git describe --long --tags --match "[0-9]*" | sed 's/\([^-]*-g\)/r\1/;s/-/./g'
%global debug_package %{nil}

Name:           kwin-effects-yet-another-magic-lamp-reloaded-git
Version:        %{lowpan_versao}
Release:        1%{?dist}
Summary:        (LowPan: fallback sem painel) Yet Another Magic Lamp para o Plasma 6.6+ no Wayland
License:        GPL-2.0-only
URL:            https://github.com/koryboc/kwin-effects-yet-another-magic-lamp-reloaded
Vendor:         LowPan Shells
Source0:        %{name}.tar.gz
Patch0:         lowpan-fallback-sem-painel.patch

BuildRequires:  cmake
BuildRequires:  extra-cmake-modules
BuildRequires:  gcc-c++
BuildRequires:  gettext
BuildRequires:  vulkan-headers
BuildRequires:  kwin-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  kf6-kcmutils-devel
BuildRequires:  kf6-kconfig-devel
BuildRequires:  kf6-kconfigwidgets-devel
BuildRequires:  kf6-kcoreaddons-devel
BuildRequires:  kf6-kwindowsystem-devel
BuildRequires:  libdrm-devel
BuildRequires:  libepoxy-devel
BuildRequires:  wayland-devel
Requires:       kwin

%description
Fork do Yet Another Magic Lamp (efeito de minimizar do KWin) com o patch lowpan-fallback-sem-painel: sem ícone no
painel, a janela vai para a dock do LowPan.

%prep
%autosetup -n %{name} -p1

%build
%cmake -DCMAKE_BUILD_TYPE=Release
%cmake_build

%install
%cmake_install
( cd %{buildroot} && find . \( -type f -o -type l \) | sed 's|^\.||' ) > arquivos.lst

%files -f arquivos.lst
