/*
 * keyd - OpenBSD virtual keyboard through vkbd(4).
 */

#include <sys/ioctl.h>
#include <sys/time.h>
#include <dev/wscons/wsconsio.h>
#include <errno.h>
#include <stdarg.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

#include "../vkbd.h"
#include "../log.h"
#include "../wscons-common.h"

struct vkbd {
	int fd;
};

struct vkbd *vkbd_init(const char *name)
{
	struct vkbd *vkbd;
	int fd;

	wscons_keymap_init();
	if ((fd = open(VKBD_PATH, O_WRONLY | O_CLOEXEC)) == -1) {
		perror(VKBD_PATH " (is the kernel built with vkbd?)");
		exit(-1);
	}
	vkbd = calloc(1, sizeof *vkbd);
	vkbd->fd = fd;
	return vkbd;
}

void vkbd_send_key(const struct vkbd *vkbd, uint8_t code, int state)
{
	struct vkbd_input vi;

	if (!keyd_to_wscons[code]) {
		dbg("no wscons keycode for %d", code);
		return;
	}
	vi.type = state ? WSCONS_EVENT_KEY_DOWN : WSCONS_EVENT_KEY_UP;
	vi.value = keyd_to_wscons[code];
	if (ioctl(vkbd->fd, VKBDIOINPUT, &vi) == -1)
		perror("VKBDIOINPUT");
}

/* ponytail: keyboard only; mouse actions in keyd configs do nothing here */
void vkbd_mouse_move(const struct vkbd *vkbd, int x, int y) {}
void vkbd_mouse_move_abs(const struct vkbd *vkbd, int x, int y) {}
void vkbd_mouse_scroll(const struct vkbd *vkbd, int x, int y) {}

void free_vkbd(struct vkbd *vkbd)
{
	close(vkbd->fd);
	free(vkbd);
}
