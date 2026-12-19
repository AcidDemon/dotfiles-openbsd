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

#ifndef _DEV_VKBDVAR_H_
#define _DEV_VKBDVAR_H_

#include <sys/ioccom.h>

/*
 * A key event to feed into a vkbd(4) keyboard: type is
 * WSCONS_EVENT_KEY_DOWN or WSCONS_EVENT_KEY_UP, value a pckbd(4)
 * keycode.  Issued on /dev/vkbdN, opened for writing.
 */
struct vkbd_input {
	u_int	type;
	int	value;
};

#define VKBDIOINPUT	_IOW('V', 0x60, struct vkbd_input)
/* unit number of the wskbd the keys come out of */
#define VKBDIOGUNIT	_IOR('V', 0x61, int)

#endif /* _DEV_VKBDVAR_H_ */
