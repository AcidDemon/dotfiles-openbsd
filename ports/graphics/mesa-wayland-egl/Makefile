COMMENT =	Mesa libEGL with the Wayland platform, for Wayland clients

V =		25.0.7
DISTNAME =	mesa-wayland-egl-${V}
REVISION =	0
DISTFILES =	xenocara.tar.gz
SITES =		https://cdn.openbsd.org/pub/OpenBSD/8.0/
DIST_SUBDIR =	xenocara-8.0

CATEGORIES =	graphics wayland

# MIT
PERMIT_PACKAGE =	Yes

# plain file in a private dir, not @lib, so ldconfig never sees it next to
# the xbase libEGL; that also keeps it out of WANTLIB checks

BUILD_DEPENDS =	wayland/wayland-protocols
RUN_DEPENDS =	wayland/wayland

WRKSRC =	${WRKDIR}/lib/mesa
NO_TEST =	Yes

do-extract:
	cd ${WRKDIR} && tar -xzf ${FULLDISTDIR}/xenocara.tar.gz ./lib/mesa

MESA_LIBS =	libloader libloader_x11 libpipe_loader_dynamic libxmlconfig \
		libmesa_util libmesa_util_sse41 libmesa_util_c11

do-configure:
	mkdir -p ${WRKSRC}/generated/wl ${WRKSRC}/mk/libEGL-wl/obj
.for l in ${MESA_LIBS}
	mkdir -p ${WRKSRC}/mk/${l}/obj
.endfor
	cd ${WRKSRC} && \
	X=src/egl/wayland/wayland-drm/wayland-drm.xml && \
	D=${LOCALBASE}/share/wayland-protocols/unstable/linux-dmabuf/linux-dmabuf-unstable-v1.xml && \
	for t in private-code client-header server-header; do \
		case $$t in private-code) s=protocol.c;; client-header) s=client-protocol.h;; *) s=server-protocol.h;; esac; \
		wayland-scanner $$t $$X generated/wl/wayland-drm-$$s; \
		wayland-scanner $$t $$D generated/wl/linux-dmabuf-unstable-v1-$$s; \
	done
	cp ${WRKSRC}/mk/libEGL/shlib_version ${WRKSRC}/mk/libEGL-wl/
	awk '/^\.include "\.\.\/Makefile\.inc"/{while((getline l < "${FILESDIR}/libEGL-wayland.mk")>0) print l} {print}' \
		${WRKSRC}/mk/libEGL/Makefile > ${WRKSRC}/mk/libEGL-wl/Makefile

do-build:
.for l in ${MESA_LIBS} libEGL-wl
	cd ${WRKSRC}/mk/${l} && env -i PATH=/bin:/usr/bin:${LOCALBASE}/bin HOME=${WRKDIR} /usr/bin/make -j${MAKE_JOBS} LOCALBASE=${LOCALBASE}
.endfor

do-install:
	${INSTALL_DATA_DIR} ${PREFIX}/lib/mesa-wayland
	${INSTALL_DATA} ${WRKSRC}/mk/libEGL-wl/obj/libEGL.so.2.0 ${PREFIX}/lib/mesa-wayland/
	# QtWebEngine's ANGLE dlopens libEGL.so.1, qutebrowser aborts without it
	ln -s libEGL.so.2.0 ${PREFIX}/lib/mesa-wayland/libEGL.so.1.0

.include <bsd.port.mk>
