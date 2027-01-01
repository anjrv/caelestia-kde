#include <X11/Xlib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
int main(int argc, char **argv) {
  Display *d = XOpenDisplay(NULL);
  if (!d)
    return 2;
  Window w =
      XCreateSimpleWindow(d, DefaultRootWindow(d), 0, 0, 200, 200, 0, 0, 0);
  XSelectInput(d, w, PropertyChangeMask);
  XMapWindow(d, w);
  XSync(d, False);
  usleep(250000);
  Atom a = XInternAtom(d, "CLIPBOARD", False),
       t = XInternAtom(d, argc > 2 ? argv[2] : "UTF8_STRING", False);
  XConvertSelection(d, a, t, t, w, CurrentTime);
  XEvent e;
  // Large X selections arrive in chunks. Deleting the property requests the
  // next one.
  unsigned long total = 0;
  int incr = 0;
  for (;;) {
    XNextEvent(d, &e);
    if (!incr && e.type == SelectionNotify) {
      if (e.xselection.property == None)
        return 3;
    } else if (!(incr && e.type == PropertyNotify && e.xproperty.atom == t &&
                 e.xproperty.state == PropertyNewValue))
      continue;
    unsigned char *s = NULL;
    Atom type;
    int f;
    unsigned long n, b;
    if (XGetWindowProperty(d, w, t, 0, 16777216, True, AnyPropertyType, &type,
                           &f, &n, &b, &s) != Success ||
        b)
      return 4;
    if (type == XInternAtom(d, "INCR", False)) {
      incr = 1;
      XFree(s);
      continue;
    }
    if (!n)
      return total ? 0 : 1;
    if (argc == 2)
      return !s || f != 8 || n != strlen(argv[1]) || memcmp(s, argv[1], n);
    if (f != 8 || !s || fwrite(s, 1, n, stdout) != n)
      return 5;
    total += n;
    XFree(s);
    if (!incr)
      return 0;
  }
}
