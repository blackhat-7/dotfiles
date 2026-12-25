// Sunshine's Inputtino backend emits Linux input events. Deliver them only
// to the dedicated X display, without creating any host input devices.
#include <X11/Xlib.h>
#include <X11/extensions/XTest.h>
#include <errno.h>
#include <math.h>
#include <libevdev/libevdev-uinput.h>
#include <stdlib.h>

struct libevdev_uinput {
    Display *display;
    int max_x, max_y;
    int x, y;
};

int libevdev_uinput_create_from_device(const struct libevdev *dev, int fd,
                                      struct libevdev_uinput **out) {
    if (!libevdev_has_event_code(dev, EV_KEY, KEY_A) &&
        !libevdev_has_event_code(dev, EV_KEY, BTN_LEFT))
        return -ENOTSUP;

    struct libevdev_uinput *d = calloc(1, sizeof(*d));
    if (!d) return -ENOMEM;
    d->display = XOpenDisplay(NULL);
    if (!d->display) {
        free(d);
        return -ENODEV;
    }
    if (libevdev_has_event_type(dev, EV_ABS)) {
        d->max_x = libevdev_get_abs_maximum(dev, ABS_X);
        d->max_y = libevdev_get_abs_maximum(dev, ABS_Y);
    }
    *out = d;
    return 0;
}

void libevdev_uinput_destroy(struct libevdev_uinput *d) {
    if (d) {
        XCloseDisplay(d->display);
        free(d);
    }
}

int libevdev_uinput_write_event(const struct libevdev_uinput *device,
                                unsigned type, unsigned code, int value) {
    struct libevdev_uinput *d = (struct libevdev_uinput *)device;
    Display *display = d->display;
    if (type == EV_KEY) {
        static const unsigned buttons[] = {1, 3, 2, 8, 9};
        if (code >= BTN_LEFT && code <= BTN_EXTRA)
            XTestFakeButtonEvent(display, buttons[code - BTN_LEFT], value, 0);
        else if (code <= 247)
            XTestFakeKeyEvent(display, code + 8, value, 0);
    } else if (type == EV_REL && (code == REL_WHEEL || code == REL_HWHEEL)) {
        int button = code == REL_WHEEL ? (value > 0 ? 4 : 5) : (value > 0 ? 7 : 6);
        for (int i = 0; i < abs(value); ++i) {
            XTestFakeButtonEvent(display, button, True, 0);
            XTestFakeButtonEvent(display, button, False, 0);
        }
    } else if (type == EV_REL || type == EV_ABS) {
        if (code == (type == EV_ABS ? ABS_X : REL_X)) d->x = value;
        if (code == (type == EV_ABS ? ABS_Y : REL_Y)) d->y = value;
    } else if (type == EV_SYN && code == SYN_REPORT) {
        if (d->max_x && d->max_y) {
            int screen = DefaultScreen(display);
            XTestFakeMotionEvent(display, screen,
                (int)lround((double)d->x * DisplayWidth(display, screen) / d->max_x),
                (int)lround((double)d->y * DisplayHeight(display, screen) / d->max_y), 0);
        } else if (d->x || d->y) {
            XTestFakeRelativeMotionEvent(display, d->x, d->y, 0);
            d->x = d->y = 0;
        }
        XFlush(display);
    }
    return 0;
}
