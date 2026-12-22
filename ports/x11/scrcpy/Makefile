COMMENT =	display and control Android devices over adb

V =		5.1
DIST_TUPLE =	github Genymobile scrcpy v${V} .
# the device-side server is Java built with the Android SDK; use upstream's build
SITES.srv =	https://github.com/Genymobile/scrcpy/releases/download/v${V}/
DISTFILES.srv =	scrcpy-server-v${V}
EXTRACT_ONLY =	Genymobile-scrcpy-v${V}.tar.gz

CATEGORIES =	x11

HOMEPAGE =	https://github.com/Genymobile/scrcpy

# Apache 2.0
PERMIT_PACKAGE =	Yes

WANTLIB +=	SDL3 avcodec avformat avutil c swresample usb-1.0

MODULES =	devel/meson

LIB_DEPENDS =	devel/sdl3 \
		devel/libusb1 \
		graphics/ffmpeg
RUN_DEPENDS =	devel/adb

CONFIGURE_ARGS =	-Dcompile_server=true \
			-Dprebuilt_server=${FULLDISTDIR}/scrcpy-server-v${V} \
			-Dv4l2=false \
			-Dvaapi=false

# meson sets _POSIX_C_SOURCE, which hides SOCK_CLOEXEC without this
CFLAGS +=	-D_BSD_SOURCE

NO_TEST =	Yes

# upstream installs the launchers on Linux only
post-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/applications
	${INSTALL_DATA} ${WRKSRC}/app/data/scrcpy.desktop \
		${WRKSRC}/app/data/scrcpy-console.desktop \
		${PREFIX}/share/applications/

.include <bsd.port.mk>
