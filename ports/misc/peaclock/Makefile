COMMENT =	clock, timer and stopwatch for the terminal

V =		0.4.3
DIST_TUPLE =	github octobanana peaclock ${V} .

CATEGORIES =	misc

HOMEPAGE =	https://octobanana.com/software/peaclock

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	${COMPILER_LIBCXX} c icui18n icuuc m pthread

MODULES =	devel/cmake

LIB_DEPENDS =	textproc/icu4c

# CMakeLists links icuuc and icui18n by name without a search path
CONFIGURE_ARGS =	-DCMAKE_CXX_FLAGS="-I${LOCALBASE}/include" \
			-DCMAKE_EXE_LINKER_FLAGS="-L${LOCALBASE}/lib"

NO_TEST =	Yes

.include <bsd.port.mk>
