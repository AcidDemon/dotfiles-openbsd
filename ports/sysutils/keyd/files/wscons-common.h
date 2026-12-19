/*
 * keyd - OpenBSD wscons backend, shared by device-wscons.c and
 * vkbd-wscons.c.
 */
#ifndef WSCONS_COMMON_H
#define WSCONS_COMMON_H

#include <sys/ioctl.h>
#include <errno.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>

/*
 * pckbd(4) keycodes, as wscons delivers them, to Linux/keyd keycodes.
 * Codes 0x01-0x58 are the same in both; extended (E0) keys arrive with
 * 0x80 set, and the Pause sequence as 0x7f.
 */
static const uint8_t wscons_to_keyd_ext[][2] = {
	{ 0x54, 99 },	/* SysRq */
	{ 0x70, 93 },	/* Katakana/Hiragana */
	{ 0x73, 89 },	/* Ro */
	{ 0x79, 92 },	/* Henkan */
	{ 0x7b, 94 },	/* Muhenkan */
	{ 0x7d, 124 },	/* Yen */
	{ 0x7f, 119 },	/* Pause */
	{ 0x90, 165 },	/* Previous song */
	{ 0x99, 163 },	/* Next song */
	{ 0x9c, 96 },	/* KP Enter */
	{ 0x9d, 97 },	/* Right Ctrl */
	{ 0xa0, 113 },	/* Mute */
	{ 0xa1, 140 },	/* Calculator */
	{ 0xa2, 164 },	/* Play/Pause */
	{ 0xa4, 166 },	/* Stop */
	{ 0xae, 114 },	/* Volume down */
	{ 0xb0, 115 },	/* Volume up */
	{ 0xb2, 172 },	/* Home page */
	{ 0xb5, 98 },	/* KP / */
	{ 0xb7, 99 },	/* Print Screen */
	{ 0xb8, 100 },	/* Right Alt */
	{ 0xc6, 119 },	/* Ctrl-Break */
	{ 0xc7, 102 },	/* Home */
	{ 0xc8, 103 },	/* Up */
	{ 0xc9, 104 },	/* Page Up */
	{ 0xcb, 105 },	/* Left */
	{ 0xcd, 106 },	/* Right */
	{ 0xcf, 107 },	/* End */
	{ 0xd0, 108 },	/* Down */
	{ 0xd1, 109 },	/* Page Down */
	{ 0xd2, 110 },	/* Insert */
	{ 0xd3, 111 },	/* Delete */
	{ 0xdb, 125 },	/* Left Meta */
	{ 0xdc, 126 },	/* Right Meta */
	{ 0xdd, 127 },	/* Menu */
	{ 0xde, 116 },	/* Power */
	{ 0xdf, 142 },	/* Sleep */
	{ 0xe3, 143 },	/* Wake */
	{ 0xe5, 217 },	/* Search */
	{ 0xe6, 156 },	/* Bookmarks */
	{ 0xe7, 173 },	/* Refresh */
	{ 0xe8, 128 },	/* Stop */
	{ 0xe9, 159 },	/* Forward */
	{ 0xea, 158 },	/* Back */
	{ 0xeb, 157 },	/* My Computer */
	{ 0xec, 155 },	/* Mail */
	{ 0xed, 226 },	/* Media */
};

static uint8_t wscons_to_keyd[256];
static uint8_t keyd_to_wscons[256];

static void wscons_keymap_init(void)
{
	size_t i;

	if (wscons_to_keyd[1])
		return;
	for (i = 1; i <= 0x58; i++) {
		wscons_to_keyd[i] = i;
		keyd_to_wscons[i] = i;
	}
	for (i = 0; i < sizeof(wscons_to_keyd_ext) / sizeof(wscons_to_keyd_ext[0]); i++) {
		uint8_t w = wscons_to_keyd_ext[i][0], k = wscons_to_keyd_ext[i][1];

		wscons_to_keyd[w] = k;
		if (!keyd_to_wscons[k])
			keyd_to_wscons[k] = w;
	}
}

/* From the vkbd(4) kernel patch: dev/vkbdvar.h */
struct vkbd_input {
	unsigned int type;
	int value;
};
#define VKBDIOINPUT	_IOW('V', 0x60, struct vkbd_input)
#define VKBDIOGUNIT	_IOR('V', 0x61, int)

#define VKBD_PATH	"/dev/vkbd0"

/* the wskbd unit vkbd's keys come out of, which keyd must not grab */
static int wscons_vkbd_unit(void)
{
	int fd, unit = -1;

	if ((fd = open(VKBD_PATH, O_RDONLY | O_CLOEXEC)) == -1)
		return -1;
	if (ioctl(fd, VKBDIOGUNIT, &unit) == -1)
		unit = -1;
	close(fd);
	return unit;
}

#endif
