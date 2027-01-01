// Offer exactly the requested targets. Toolkit clipboard APIs add aliases.
#include "proto.h"
#include <string.h>
#include <unistd.h>
static struct wl_seat *seat;
static struct ext_data_control_manager_v1 *mgr;
static void global(void *u, struct wl_registry *r, uint32_t n, const char *i,
                   uint32_t v) {
  if (!strcmp(i, "wl_seat"))
    seat = wl_registry_bind(r, n, &wl_seat_interface, 1);
  if (!strcmp(i, "ext_data_control_manager_v1"))
    mgr = wl_registry_bind(r, n, &ext_data_control_manager_v1_interface, 1);
}
static void send_data(void *u, struct ext_data_control_source_v1 *s,
                      const char *m, int fd) {
  write(fd, u, strlen(u));
  close(fd);
}
static void cancel(void *u, struct ext_data_control_source_v1 *s) { _exit(0); }
int main(int argc, char **argv) {
  struct wl_display *d = wl_display_connect(NULL);
  if (!d)
    return 2;
  wl_registry_add_listener(wl_display_get_registry(d),
                           &(struct wl_registry_listener){global, NULL}, NULL);
  wl_display_roundtrip(d);
  if (!seat || !mgr)
    return 2;
  struct ext_data_control_device_v1 *dev =
      ext_data_control_manager_v1_get_data_device(mgr, seat);
  struct ext_data_control_source_v1 *s =
      ext_data_control_manager_v1_create_data_source(mgr);
  ext_data_control_source_v1_add_listener(
      s, &(struct ext_data_control_source_v1_listener){send_data, cancel},
      argv[1]);
  for (int i = 2; i < argc; i++)
    ext_data_control_source_v1_offer(s, argv[i]);
  ext_data_control_device_v1_set_selection(dev, s);
  while (wl_display_dispatch(d) >= 0) {
  }
}
