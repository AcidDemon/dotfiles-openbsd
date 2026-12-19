# openbsd: xenocara builds libEGL for X11 and DRM only; add the Wayland platform
SRCS+=	platform_wayland.c wayland-drm.c wayland-drm-protocol.c \
	linux-dmabuf-unstable-v1-protocol.c loader_wayland_helper.c
CPPFLAGS+=	-DHAVE_WAYLAND_PLATFORM \
		-I${.CURDIR}/../../generated/wl \
		-I${.CURDIR}/../../src/egl/wayland/wayland-drm \
		-I${LOCALBASE}/include
LDADD+=	-L${LOCALBASE}/lib -lwayland-client -lwayland-server
.PATH:	${.CURDIR}/../../src/egl/wayland/wayland-drm
.PATH:	${.CURDIR}/../../generated/wl
.PATH:	${.CURDIR}/../../src/loader

