/*	$OpenBSD$	*/
/*
 * Copyright (c) 2026 AcidDemon
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 * ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 * OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 */

/*
 * Userland-fed keyboard.  A key remapping daemon opens the physical
 * keyboard's /dev/wskbdN, which takes it out of the mux, and replays
 * the remapped keys through /dev/vkbdN, which feeds the wskbd attached
 * here.  It speaks pckbd(4) keycodes, so the console keymap and every
 * wscons consumer treat it as a PC keyboard.  Keys go in through a
 * device of its own so the daemon never holds the wskbd node open:
 * wskbdclose() only runs on the last close, and a second opener would
 * leave the wskbd busy for the next reader.
 */

#include <sys/param.h>
#include <sys/systm.h>
#include <sys/device.h>
#include <sys/fcntl.h>
#include <sys/ioctl.h>
#include <sys/proc.h>
#include <sys/conf.h>
#include <sys/event.h>

#include <dev/wscons/wsconsio.h>
#include <dev/wscons/wskbdvar.h>
#include <dev/wscons/wsksymdef.h>

#include <dev/vkbdvar.h>

struct vkbd_softc {
	struct device	 sc_dev;
	struct device	*sc_wskbddev;
	int		 sc_enabled;
	int		 sc_leds;
};

int	vkbd_match(struct device *, void *, void *);
void	vkbd_attach(struct device *, struct device *, void *);

int	vkbd_enable(void *, int);
void	vkbd_set_leds(void *, int);
int	vkbd_ioctl(void *, u_long, caddr_t, int, struct proc *);

extern const struct wskbd_mapdata pckbd_keymapdata;

const struct cfattach vkbd_ca = {
	sizeof(struct vkbd_softc), vkbd_match, vkbd_attach
};

struct cfdriver vkbd_cd = {
	NULL, "vkbd", DV_DULL
};

const struct wskbd_accessops vkbd_accessops = {
	vkbd_enable,
	vkbd_set_leds,
	vkbd_ioctl,
};

int
vkbd_match(struct device *parent, void *match, void *aux)
{
	return (1);
}

void
vkbd_attach(struct device *parent, struct device *self, void *aux)
{
	struct vkbd_softc *sc = (struct vkbd_softc *)self;
	struct wskbddev_attach_args a;

	printf("\n");

	a.console = 0;
	a.keymap = &pckbd_keymapdata;
	a.accessops = &vkbd_accessops;
	a.accesscookie = sc;
	a.audiocookie = NULL;

	sc->sc_wskbddev = config_found(self, &a, wskbddevprint);
}

int
vkbd_enable(void *v, int on)
{
	struct vkbd_softc *sc = v;

	sc->sc_enabled = on;
	return (0);
}

void
vkbd_set_leds(void *v, int leds)
{
	struct vkbd_softc *sc = v;

	sc->sc_leds = leds;
}

int
vkbd_ioctl(void *v, u_long cmd, caddr_t data, int flag, struct proc *p)
{
	struct vkbd_softc *sc = v;

	switch (cmd) {
	case WSKBDIO_GTYPE:
		*(int *)data = WSKBD_TYPE_PC_XT;
		return (0);
	case WSKBDIO_SETLEDS:
		sc->sc_leds = *(int *)data;
		return (0);
	case WSKBDIO_GETLEDS:
		*(int *)data = sc->sc_leds;
		return (0);
#ifdef WSDISPLAY_COMPAT_RAWKBD
	case WSKBDIO_SETMODE:
		return (0);
#endif
	}
	return (-1);
}

int
vkbdopen(dev_t dev, int flag, int mode, struct proc *p)
{
	int unit = minor(dev);

	if (unit >= vkbd_cd.cd_ndevs || vkbd_cd.cd_devs[unit] == NULL)
		return (ENXIO);
	/* whoever can type here can type as any user */
	return (suser(p));
}

int
vkbdclose(dev_t dev, int flag, int mode, struct proc *p)
{
	return (0);
}

int
vkbdioctl(dev_t dev, u_long cmd, caddr_t data, int flag, struct proc *p)
{
	struct vkbd_softc *sc = vkbd_cd.cd_devs[minor(dev)];
	struct vkbd_input *vi;
	int s;

	if (sc == NULL || sc->sc_wskbddev == NULL)
		return (ENXIO);

	switch (cmd) {
	case VKBDIOGUNIT:
		*(int *)data = sc->sc_wskbddev->dv_unit;
		return (0);
	case VKBDIOINPUT:
		if ((flag & FWRITE) == 0)
			return (EBADF);
		vi = (struct vkbd_input *)data;
		if (vi->type != WSCONS_EVENT_KEY_DOWN &&
		    vi->type != WSCONS_EVENT_KEY_UP)
			return (EINVAL);
		if (vi->value < 0 || vi->value > 0xff)
			return (EINVAL);
		s = spltty();
		wskbd_input(sc->sc_wskbddev, vi->type, vi->value);
		splx(s);
		return (0);
	}
	return (ENOTTY);
}

int
vkbdkqfilter(dev_t dev, struct knote *kn)
{
	return (EOPNOTSUPP);
}
