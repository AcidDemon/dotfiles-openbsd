COMMENT =	QML based display manager

V =		0.21.0
COMMIT =	c2b97dd63f726fa3db7f699bb40b2be3e62b8df5
DIST_TUPLE =	github sddm sddm ${COMMIT} .
# upstream master 36 commits past v0.21.0, as FreeBSD ships
PKGNAME =	sddm-${V}pl36
REVISION =	6

CATEGORIES =	x11

HOMEPAGE =	https://github.com/sddm/sddm

# GPLv2+, themes CC-BY 3.0/4.0
PERMIT_PACKAGE =	Yes

MODULES =	devel/cmake \
		x11/qt6

BUILD_DEPENDS =	x11/qt6/qttools

RUN_DEPENDS =	sysutils/seatd \
		wayland/cage \
		x11/qt6/qtdeclarative

CONFIGURE_ARGS =	-DBUILD_WITH_QT6=ON \
			-DBUILD_MAN_PAGES=OFF \
			-DENABLE_JOURNALD=OFF \
			-DNO_SYSTEMD=ON \
			-DCMAKE_INSTALL_SYSCONFDIR=${SYSCONFDIR} \
			-DSTATE_DIR=/var/db/sddm \
			-DRUNTIME_DIR=/var/run/sddm \
			-DSDDM_INITIAL_VT=5 \
			-DUID_MIN=1000 \
			-DUID_MAX=60000 \
			-DCMAKE_POLICY_VERSION_MINIMUM=3.5

NO_TEST =	Yes

post-extract:
	cp ${FILESDIR}/BsdAuthBackend.cpp ${FILESDIR}/BsdAuthBackend.h \
		${WRKSRC}/src/helper/backend/

post-install:
	${INSTALL_DATA_DIR} ${PREFIX}/lib/sddm/sddm.conf.d
	${INSTALL_DATA} ${FILESDIR}/sddm.conf \
		${PREFIX}/lib/sddm/sddm.conf.d/00-openbsd.conf
	${INSTALL_SCRIPT} ${FILESDIR}/sddm-cage-hold ${PREFIX}/libexec/

.include <bsd.port.mk>
