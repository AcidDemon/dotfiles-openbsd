/*
 * keyd - OpenBSD wscons(4) input backend.
 *
 * Opening /dev/wskbdN for reading takes the keyboard out of the wsmux,
 * which is the grab: from then on only keyd sees its keys, and the
 * remapped keys come back through vkbd(4).
 */

#include "keyd.h"

#include <sys/ioctl.h>
#include <sys/time.h>
#include <dev/wscons/wsconsio.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "wscons-common.h"

#define WSKBD_MAX	10

static int device_open(int n, struct device *dev)
{
	char path[32];
	int fd;

	snprintf(path, sizeof path, "/dev/wskbd%d", n);

	if ((fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)) == -1) {
		if (errno == EBUSY)
			keyd_log("r{WARNING:} %s is held by another program, skipping\n", path);
		return -1;
	}

	memset(dev, 0, sizeof *dev);
	dev->fd = fd;
	dev->capabilities = CAP_KEYBOARD | CAP_KEY;
	dev->grabbed = 1;
	snprintf(dev->path, sizeof dev->path, "%s", path);
	snprintf(dev->name, sizeof dev->name, "wskbd%d", n);
	snprintf(dev->id, sizeof dev->id, "0001:0001:%08x", n);
	return 0;
}

int device_scan(struct device devices[MAX_DEVICES])
{
	int i, n = 0, vkbd_unit;

	wscons_keymap_init();
	if ((vkbd_unit = wscons_vkbd_unit()) == -1) {
		keyd_log("r{ERROR:} cannot query %s, not grabbing any keyboard\n", VKBD_PATH);
		return 0;
	}
	for (i = 0; i < WSKBD_MAX && n < MAX_DEVICES; i++)
		if (i != vkbd_unit && device_open(i, &devices[n]) == 0)
			n++;
	return n;
}

int device_grab(struct device *dev)
{
	struct wscons_event ev;

	while (read(dev->fd, &ev, sizeof ev) > 0)
		;
	dev->grabbed = 1;
	return 0;
}

/* closing hands the keyboard back to the mux */
int device_ungrab(struct device *dev)
{
	if (!dev->grabbed)
		return 0;
	close(dev->fd);
	dev->fd = -1;
	dev->grabbed = 0;
	return 0;
}

struct device_event *device_read_event(struct device *dev)
{
	static struct device_event devev;
	struct wscons_event ev;
	ssize_t n;

	if (dev->fd == -1)
		return NULL;

	n = read(dev->fd, &ev, sizeof ev);
	if (n == 0 || (n == -1 && errno != EAGAIN && errno != EINTR)) {
		devev.type = DEV_REMOVED;
		return &devev;
	}
	if (n != sizeof ev)
		return NULL;

	switch (ev.type) {
	case WSCONS_EVENT_KEY_DOWN:
	case WSCONS_EVENT_KEY_UP:
		if (ev.value < 0 || ev.value > 0xff || !wscons_to_keyd[ev.value]) {
			dbg("unmapped wscons keycode: 0x%x", ev.value);
			return NULL;
		}
		devev.type = DEV_KEY;
		devev.code = wscons_to_keyd[ev.value];
		devev.pressed = ev.type == WSCONS_EVENT_KEY_DOWN;
		dbg2("key %s %s", KEY_NAME(devev.code), devev.pressed ? "down" : "up");
		return &devev;
	default:
		return NULL;
	}
}

void device_set_led(const struct device *dev, int led, int state)
{
	int leds, bit;

	switch (led) {
	case LED_CAPSL:	bit = WSKBD_LED_CAPS; break;
	case LED_NUML:	bit = WSKBD_LED_NUM; break;
	case LED_SCROLLL: bit = WSKBD_LED_SCROLL; break;
	default:	return;
	}
	if (dev->fd == -1 || ioctl(dev->fd, WSKBDIO_GETLEDS, &leds) == -1)
		return;
	leds = state ? leds | bit : leds & ~bit;
	ioctl(dev->fd, WSKBDIO_SETLEDS, &leds);
}

/*
 * ponytail: no hotplug; wscons has no device-arrival notification
 * short of polling.  A keyboard plugged in later needs a keyd restart.
 */
int devmon_create(void)
{
	static int fds[2];

	if (pipe(fds) == -1) {
		perror("pipe");
		exit(-1);
	}
	return fds[0];
}

int devmon_read_device(int fd, struct device *dev)
{
	return -1;
}
