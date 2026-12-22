COMMENT =	console audio visualizer

V =		1.0.0
DIST_TUPLE =	github karlstav cava ${V} .

CATEGORIES =	audio

HOMEPAGE =	https://github.com/karlstav/cava

# MIT
PERMIT_PACKAGE =	Yes

# libtool pulls in the whole SDL2 link line
WANTLIB +=	SDL2 X11 Xcursor Xext Xfixes Xi Xrandr Xrender Xss c curses \
		fftw3 iconv iniparser m pthread samplerate sndio usbhid xcb

LIB_DEPENDS =	devel/iniparser \
		devel/sdl2 \
		math/fftw3

CONFIGURE_STYLE =	autoreconf
AUTOCONF_VERSION =	2.72
AUTOMAKE_VERSION =	1.17
BUILD_DEPENDS =	devel/libtool

# input comes from sndio; the other backends would only add dependencies
CONFIGURE_ARGS =	--disable-input-jack \
			--disable-input-pipewire \
			--disable-input-portaudio \
			--disable-input-pulse

# configure looks for iniparser with a bare -liniparser
CONFIGURE_ENV =	CPPFLAGS="-I${LOCALBASE}/include" \
		LDFLAGS="-L${LOCALBASE}/lib"

NO_TEST =	Yes

# autogen.sh writes the version from git, which the tarball lacks;
# OpenBSD keeps the librt functions in libc
post-patch:
	echo ${V} > ${WRKSRC}/version
	sed -i "s/ -lrt$$//" ${WRKSRC}/Makefile.am

.include <bsd.port.mk>
