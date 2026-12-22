COMMENT =	SVG-based theme engine for Qt

V =		1.1.9
DIST_TUPLE =	github tsujan Kvantum V${V} .
PKGNAME =	kvantum-${V}
WRKSRC =	${WRKDIST}/Kvantum

CATEGORIES =	x11

HOMEPAGE =	https://github.com/tsujan/Kvantum

# GPLv3+
PERMIT_PACKAGE =	Yes

WANTLIB +=	${COMPILER_LIBCXX} GL ICE Qt6Core Qt6Gui Qt6Svg Qt6Widgets
WANTLIB +=	SM X11 Xext c m

MODULES =	devel/cmake \
		x11/qt6

BUILD_DEPENDS =	x11/qt6/qttools
LIB_DEPENDS =	x11/qt6/qtsvg

# KWindowSystem only adds blur behind translucent menus on KDE
CONFIGURE_ARGS =	-DWITHOUT_KF=ON \
			-DCMAKE_INSTALL_PREFIX=${PREFIX}

NO_TEST =	Yes

.include <bsd.port.mk>
