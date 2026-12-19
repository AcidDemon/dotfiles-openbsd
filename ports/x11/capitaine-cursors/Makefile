COMMENT =	X cursor theme inspired by macOS, based on KDE Breeze

DIST_TUPLE =	github keeferrourke capitaine-cursors r4 .
PKGNAME =	capitaine-cursors-4

CATEGORIES =	x11

HOMEPAGE =	https://github.com/keeferrourke/capitaine-cursors

# LGPLv3
PERMIT_PACKAGE =	Yes

BUILD_DEPENDS =	graphics/inkscape \
		shells/bash \
		x11/xcursorgen

NO_TEST =	Yes

# the same two variants and names as nixpkgs
do-build:
.for v in dark light
	cd ${WRKSRC} && HOME=${WRKDIR} ${LOCALBASE}/bin/bash ./build.sh --max-dpi xhd --type ${v}
.endfor

do-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/icons
	cp -R ${WRKSRC}/dist/dark ${PREFIX}/share/icons/capitaine-cursors
	cp -R ${WRKSRC}/dist/light ${PREFIX}/share/icons/capitaine-cursors-white

.include <bsd.port.mk>
