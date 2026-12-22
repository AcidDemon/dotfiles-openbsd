COMMENT =	painless compression and decompression

DIST_TUPLE =	github ouch-org ouch 0.8.3 .

CATEGORIES =	archivers

HOMEPAGE =	https://github.com/ouch-org/ouch

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} ${COMPILER_LIBCXX} m

MODULES =	devel/cargo

# bzip3 runs bindgen at build time
BUILD_DEPENDS =	devel/llvm/22
MAKE_ENV +=	LIBCLANG_PATH=${LOCALBASE}/llvm22/lib

# the module removes bundled -sys sources; zstd-sys then finds no libzstd to link
MODCARGO_CRATES_KEEP +=	zstd-sys

CONFIGURE_STYLE =	cargo

NO_TEST =	Yes

.include "crates.inc"

.include <bsd.port.mk>
