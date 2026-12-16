#include <sys/types.h>
#include <sys/socket.h>

#include <net/if.h>

#include <err.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

struct led {
	const char *path;
	int fd;
	bool on;
};

struct port {
	const char *name;
	struct led led;
	bool linked;
	uint64_t rx;
	uint64_t tx;
};

static volatile sig_atomic_t stopping;

static void
stop(int signal_number)
{
	(void)signal_number;
	stopping = 1;
}

static void
set_led(struct led *led, bool on)
{
	if (led->on == on)
		return;

	if (write(led->fd, on ? "1" : "0", 1) != 1)
		err(1, "%s", led->path);
	led->on = on;
}

static void
open_led(struct led *led)
{
	led->fd = open(led->path, O_WRONLY);
	if (led->fd == -1)
		err(1, "%s", led->path);

	/* Initialize even when firmware previously left the LED lit. */
	led->on = true;
	set_led(led, false);
}

static void
update_port(struct port *port, const struct ifaddrs *interfaces)
{
	const struct if_data *data = NULL;
	bool linked = false;
	bool activity = false;

	for (const struct ifaddrs *ifa = interfaces; ifa != NULL;
	    ifa = ifa->ifa_next) {
		if (ifa->ifa_addr != NULL && ifa->ifa_addr->sa_family == AF_LINK &&
		    strcmp(ifa->ifa_name, port->name) == 0) {
			data = ifa->ifa_data;
			linked = data != NULL && (ifa->ifa_flags & IFF_UP) &&
			    data->ifi_link_state == LINK_STATE_UP;
			break;
		}
	}

	if (linked) {
		activity = port->linked &&
		    (data->ifi_ipackets != port->rx || data->ifi_opackets != port->tx);
		port->rx = data->ifi_ipackets;
		port->tx = data->ifi_opackets;
	}
	port->linked = linked;

	/* A busy link alternates between on and off at the sampling rate. */
	set_led(&port->led, linked && (!activity || !port->led.on));
}

int
main(void)
{
	struct led sys = { .path = "/dev/led/r5c-sys" };
	struct led wl = { .path = "/dev/led/r5c-wl" };
	struct port lan = { .name = "rge0", .led.path = "/dev/led/r5c-lan" };
	struct port wan = { .name = "rge1", .led.path = "/dev/led/r5c-wan" };
	const struct timespec interval = { .tv_nsec = 150000000 };
	struct sigaction action = { .sa_handler = stop };
	struct ifaddrs *interfaces;

	sigemptyset(&action.sa_mask);
	if (sigaction(SIGTERM, &action, NULL) == -1 ||
	    sigaction(SIGINT, &action, NULL) == -1)
		err(1, "sigaction");

	open_led(&sys);
	open_led(&wl);
	open_led(&lan.led);
	open_led(&wan.led);
	set_led(&sys, true);

	while (!stopping) {
		if (getifaddrs(&interfaces) == 0) {
			update_port(&lan, interfaces);
			update_port(&wan, interfaces);
			freeifaddrs(interfaces);
		}
		nanosleep(&interval, NULL);
	}

	set_led(&lan.led, false);
	set_led(&wan.led, false);
	set_led(&sys, false);
	return (0);
}
