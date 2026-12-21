COMMENT =	Firefox-based browser with vertical tabs and workspaces
ONLY_FOR_ARCHS =	amd64 aarch64

# Zen follows Firefox closely: take MOZILLA_VERSION from surfer.json at the
# release tag, and MOZILLA_PROFDATA_TASKID, SO_VERSION and patches/ from
# www/mozilla-firefox at that version.
V =			1.27.1
MOZILLA_VERSION =	162.0.1
MOZILLA_BRANCH =	release
MOZILLA_PROJECT =	zen
MOZILLA_CODENAME =	browser
MOZILLA_PROFDATA_TASKID =	eZaG4D_ES8C6928QF5FohA

DISTNAME =	zen-${V}b
PKGNAME =	zen-browser-${V}
DISTFILES =	${DISTNAME}.source.tar.zst{zen.source.tar.zst}
DISTFILES.profdata =	firefox-${MOZILLA_VERSION}.source-profdata.tar.xz{profdata.tar.xz}
SITES =		https://github.com/zen-browser/desktop/releases/download/${V}b/
# the source tarball has no top directory, post-extract handles it
EXTRACT_ONLY =	firefox-${MOZILLA_VERSION}.source-profdata.tar.xz

HOMEPAGE =	https://zen-browser.app/
MAINTAINER =	The OpenBSD ports mailing-list <ports@openbsd.org>
SO_VERSION =	169.0
MOZILLA_LIBS =	mozavcodec mozavutil mozgtk mozinference mozwayland xul clearkey gkcodecs lgpllibs mozsqlite3

CATEGORIES =	www

# MPL-2.0
PERMIT_PACKAGE =	Yes

MODULES =	www/mozilla lang/python
MODPY_RUNDEP =	No

COMPILER =	ports-clang
MODCLANG_VERSION =	22

BUILD_DEPENDS +=	lang/node
BUILD_DEPENDS +=	devel/cbindgen>=0.29.4
BUILD_DEPENDS +=	lang/wasi-sdk/compiler-rt>=22.1.5p1 \
			lang/wasi-sdk/libcxx>=21.1.5p1 \
			lang/wasi-libc>=0.20251114p1
BUILD_DEPENDS +=	devel/py-setuptools

RUN_DEPENDS =	graphics/ffmpeg

WANTLIB +=	Xrandr

CONFIGURE_STYLE =	simple
CONFIGURE_SCRIPT =	${MODPY_BIN} ${WRKSRC}/configure.py
CONFIGURE_ARGS +=	--prefix=${PREFIX} \
			--enable-release \
			--enable-sandbox \
			--enable-forkserver \
			--enable-lto=thin \
			--with-wasi-sysroot=${LOCALBASE}/share/wasi-sysroot
# what surfer writes into the mozconfig of a release build
CONFIGURE_ARGS +=	--with-app-name=${MOZILLA_PROJECT} \
			--with-app-basename=Zen \
			--with-branding=browser/branding/release \
			--with-distribution-id=app.zen-browser \
			--with-unsigned-addon-scopes=app,system \
			--enable-update-channel=release
MAKE_ENV +=	BUILD_VERBOSE_LOG="1" CARGOFLAGS="-j${MAKE_JOBS}" \
		ZEN_FIREFOX_VERSION=${MOZILLA_VERSION}
.if ${MACHINE_ARCH} == aarch64
# see www/mozilla-firefox
CONFIGURE_ENV +=	CPPFLAGS="-fno-ret-protector -Wno-backend-plugin"
.else
CONFIGURE_ENV +=	CPPFLAGS=-Wno-backend-plugin
.endif
CONFIGURE_ENV +=	LDFLAGS="-Wl,--threads=4 --ld-path=${WRKDIR}/bin/ld"
CONFIGURE_ENV +=	MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none

MOZILLA_USE_MACH =	Yes
MOZILLA_USE_DBUS =	Yes
MOZILLA_USE_SYSTEM_AV1 =	Yes

NO_TEST =	Yes

LIBDIR =	${PREFIX}/lib/${MOZILLA_PROJECT}

post-extract:
	mkdir ${WRKDIST}
	zstdcat ${FULLDISTDIR}/${DISTNAME}.source.tar.zst | \
		${TAR} -C ${WRKDIST} -xf -
	echo ${V}b >${WRKDIST}/browser/config/version.txt
	echo ${V}b >${WRKDIST}/browser/config/version_display.txt

post-install:
	${INSTALL_DATA_DIR} ${LIBDIR}/browser/defaults/preferences \
		${LIBDIR}/distribution ${PREFIX}/share/{applications,fonts}
	${SUBST_DATA} ${FILESDIR}/all-openbsd.js \
		${LIBDIR}/browser/defaults/preferences/all-openbsd.js
.for f in unveil pledge
.  for t in content gpu main rdd utility
	${INSTALL_DATA} ${FILESDIR}/${f}.${t} \
		${LIBDIR}/browser/defaults/preferences/
.  endfor
.endfor
	echo "[Global]\nid=OpenBSD\nversion=${OSREV}\nabout=Zen Browser for OpenBSD\n" > \
		${LIBDIR}/distribution/distribution.ini
	${INSTALL_DATA} ${FILESDIR}/zen.desktop ${PREFIX}/share/applications/
	# TwemojiMozilla.ttf is only found below share/fonts
	mv ${LIBDIR}/fonts ${PREFIX}/share/fonts/${MOZILLA_PROJECT}
.for s in 16 22 24 32 48 64 128 256 512
	${INSTALL_DATA_DIR} ${PREFIX}/share/icons/hicolor/${s}x${s}/apps
	${INSTALL_DATA} ${WRKSRC}/browser/branding/release/default${s}.png \
		${PREFIX}/share/icons/hicolor/${s}x${s}/apps/zen-browser.png
.endfor
	# default.png is what window managers without ICCCM support pick up
	ln -f ${LIBDIR}/browser/chrome/icons/default/default{48,}.png

.include <bsd.port.mk>
