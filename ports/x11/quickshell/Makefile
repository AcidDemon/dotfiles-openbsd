COMMENT =	toolkit for building desktop shells with QtQuick

V =		0.3.2
DIST_TUPLE =	github quickshell-mirror quickshell v${V} .
PKGNAME =	quickshell-${V}
REVISION =		0

CATEGORIES =	x11 wayland

HOMEPAGE =	https://quickshell.org/

# LGPLv3
PERMIT_PACKAGE =	Yes

WANTLIB += ${COMPILER_LIBCXX} EGL GL Qt6Core Qt6DBus Qt6Gui Qt6Network
WANTLIB += Qt6OpenGL Qt6Qml Qt6QmlMeta Qt6QmlModels Qt6QmlWorkerScript
WANTLIB += Qt6Quick Qt6WaylandClient Qt6Widgets c drm gbm gio-2.0
WANTLIB += glib-2.0 gobject-2.0 intl m pipewire-0.3 polkit-agent-1 polkit-gobject-1
WANTLIB += wayland-client wayland-cursor xkbcommon

MODULES =	devel/cmake \
		x11/qt6

BUILD_DEPENDS =	devel/cli11 \
		graphics/spirv-tools \
		graphics/vulkan-headers \
		wayland/wayland-protocols \
		x11/qt6/qtshadertools

LIB_DEPENDS =	multimedia/pipewire/pipewire,-libs \
		sysutils/polkit \
		wayland/wayland \
		x11/qt6/qtdeclarative \
		x11/xkbcommon

RUN_DEPENDS =	devel/desktop-file-utils \
		x11/gtk+4,-guic \
		x11/qt6/qt5compat \
		x11/qt6/qtimageformats \
		x11/qt6/qtmultimedia \
		x11/qt6/qtsvg \
		x11/qt6/qtwayland

# git ls-remote --tags https://github.com/quickshell-mirror/quickshell 'v${V}^{}'
CONFIGURE_ARGS =	-DCRASH_HANDLER=OFF \
			-DDISTRIBUTOR="OpenBSD ports" \
			-DGIT_REVISION=4f508be500dea6e5732cc3d50382a0048b17e7b1 \
			-DINSTALL_QML_PREFIX=lib/qt6/qml \
			-DSERVICE_PAM=OFF \
			-DSERVICE_PIPEWIRE=ON \
			-DUSE_JEMALLOC=OFF \
			-DX11=OFF

MODCMAKE_LDFLAGS =	-L${LOCALBASE}/lib

NO_TEST =	Yes

post-build:
	${CC} ${CFLAGS} -o ${WRKBUILD}/quickshell-bsdauth \
		${FILESDIR}/quickshell-bsdauth.c

post-install:
	${INSTALL_PROGRAM} ${WRKBUILD}/quickshell-bsdauth ${PREFIX}/libexec/

.include <bsd.port.mk>
