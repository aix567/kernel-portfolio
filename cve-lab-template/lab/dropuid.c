// SPDX-License-Identifier: GPL-2.0-only
/* dropuid — drop to uid/gid 1000 and exec. Replaces busybox su in the lab,
 * which has no --reuid and can mask setuid semantics. */
#include <unistd.h>
#include <stdio.h>
#include <grp.h>

int main(int argc, char **argv)
{
	if (argc < 2) {
		fprintf(stderr, "usage: dropuid PROG [ARGS]\n");
		return 2;
	}
	if (setgroups(0, NULL) || setgid(1000) || setuid(1000)) {
		perror("dropuid");
		return 1;
	}
	execv(argv[1], argv + 1);
	perror("execv");
	return 1;
}
