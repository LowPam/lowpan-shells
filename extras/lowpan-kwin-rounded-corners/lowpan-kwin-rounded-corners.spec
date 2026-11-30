# LowPan Shells — receita do Fedora para o Rounded Corners com nomes próprios (PLANEJAMENTO §23 F3, 2026-11-27).
# Mesmo código e mesmas trocas do PKGBUILD ao lado: o %prep repete o prepare() de lá — mudou um, mudar o outro.
# Quem compila é o install/distro/fedora.sh (pkg_compilar): clona o git abaixo, gera o .tar.gz e passa a versão
# (--define "lowpan_versao …"), calculada como no pkgver() do PKGBUILD pelo comando abaixo.
#lowpan-git: https://github.com/matinlotfali/KDE-Rounded-Corners.git
#lowpan-describe: git describe --long --tags --abbrev=7 --exclude='*[a-zA-Z][a-zA-Z]*' | sed -E 's/^[^0-9]*//;s/([^-]*-g)/r\1/;s/-/./g'
%global debug_package %{nil}

Name:           lowpan-kwin-rounded-corners
Version:        %{lowpan_versao}
Release:        1%{?dist}
Summary:        Rounded Corners do KDE com nomes próprios, para o ambiente LowPan do LowPan Shells
License:        GPL-3.0-only
URL:            https://github.com/matinlotfali/KDE-Rounded-Corners
Vendor:         LowPan Shells
Source0:        %{name}.tar.gz

BuildRequires:  cmake
BuildRequires:  extra-cmake-modules
BuildRequires:  gcc-c++
BuildRequires:  ninja-build
BuildRequires:  gettext
BuildRequires:  vulkan-headers
BuildRequires:  kwin-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  kf6-kconfigwidgets-devel
BuildRequires:  kf6-ki18n-devel
BuildRequires:  kf6-kcmutils-devel
BuildRequires:  libepoxy-devel
BuildRequires:  libxcb-devel
BuildRequires:  libdrm-devel
BuildRequires:  wayland-devel
Requires:       kwin

%description
Rounded Corners (matinlotfali/KDE-Rounded-Corners) com plugin kwin4_effect_lowpancorners, módulo
kwin_lowpancorners_config e grupo [LowPan-Round-Corners] no kwinrc, para conviver com o Rounded Corners que a pessoa
já tiver. O LowPan liga este; o Plasma continua com o da pessoa (lowpan-cantos-ambiente).

%prep
%autosetup -n %{name}
# Qt6 (o upstream tirou o cmake/qtversion.cmake em 2026; sem ele não há o que trocar)
if [ -f cmake/qtversion.cmake ]; then
  sed -E -e 's&\bQUIET\b&REQUIRED&' -i cmake/qtversion.cmake
fi
# nomes próprios: plugin, módulo de configuração e o que referencia os dois
grep -rl --include=CMakeLists.txt --include='*.json' --include='*.cpp' --include='*.h' \
    -e kwin4_effect_shapecorners -e kwin_shapecorners_config src | xargs -r sed -i \
    -e 's/kwin4_effect_shapecorners/kwin4_effect_lowpancorners/g' \
    -e 's/kwin_shapecorners_config/kwin_lowpancorners_config/g'
sed -i 's/<group name="Round-Corners">/<group name="LowPan-Round-Corners">/' src/kcm/options.kcfg
sed -i -e 's#BINARY_DIR}/shapecorners#BINARY_DIR}/lowpancorners#g' src/shaders/CMakeLists.txt
sed -i -e 's/"shapecorners_core.frag"/"lowpancorners_core.frag"/' -e 's/"shapecorners.frag"/"lowpancorners.frag"/' src/Shader.cpp
sed -i 's/TRANSLATION_DOMAIN=\\"kcmcorners\\"/TRANSLATION_DOMAIN=\\"lowpankcmcorners\\"/' src/kcm/CMakeLists.txt
for f in po/*/kcmcorners.po; do if [ -f "$f" ]; then mv "$f" "$(dirname "$f")/lowpankcmcorners.po"; fi; done
# nome na lista de efeitos do KDE; desligado por padrão (quem liga é o lowpan-cantos-ambiente, só no LowPan)
sed -i -e 's/"Name": "Rounded Corners (formerly ShapeCorners)"/"Name": "Rounded Corners (LowPan Shells)"/' \
       -e 's/"EnabledByDefault": true/"EnabledByDefault": false/' src/metadata.json
# nada pode ter sobrado com o nome original nos pontos que viram arquivo instalado
! grep -rn -e kwin4_effect_shapecorners -e kwin_shapecorners_config -e '"Round-Corners"' src --include=CMakeLists.txt \
    --include='*.json' --include='*.cpp' --include='*.kcfg'

%build
%cmake -G Ninja -Wno-dev
%cmake_build

%install
%cmake_install
( cd %{buildroot} && find . \( -type f -o -type l \) | sed 's|^\.||' ) > arquivos.lst

%files -f arquivos.lst
