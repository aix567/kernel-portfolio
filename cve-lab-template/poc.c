// SPDX-License-Identifier: GPL-2.0-only
/*
 * poc.c — STUB. Replace with the trigger for your CVE.
 *
 * Contract:
 *   - default mode: reach the bug, let KASAN print, exit 0 either way
 *   - --assert: exit 0 only on the corrupted state you are proving
 *   - --no-color: no ANSI, for CI logs
 *   - refuse to run on kernels outside the vulnerable range (read /proc/version)
 *
 * Keep the trigger as small as it can be: the smallest program that produces the
 * splat is the one a reader trusts.
 */
#include <stdio.h>
#include <string.h>

int main(int argc, char **argv)
{
	int assert_mode = 0;

	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--assert"))
			assert_mode = 1;
		else if (!strcmp(argv[i], "--no-color"))
			;
		else {
			fprintf(stderr, "usage: %s [--assert] [--no-color]\n", argv[0]);
			return 2;
		}
	}

	fprintf(stderr, "[*] TODO: trigger\n");

	if (assert_mode) {
		fprintf(stderr, "[-] no trigger yet\n");
		return 1;
	}
	return 0;
}
