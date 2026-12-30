/* x86-probe.c — x86_64 探针 APP（box64 验收用；host 侧编译为非 PIE 静态 ELF，输出确定）。
 * 用法: probe-x86_64            → 输出 probe_rc=0，退出码 0
 *       probe-x86_64 --fail     → 输出 probe_rc=7，退出码 7（验证退出码透传）
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/utsname.h>
#include <unistd.h>
#include <stdint.h>

int main(int argc, char **argv)
{
    struct utsname u;
    uint64_t acc = 0;
    for (int i = 0; i < 64; i++)
        acc = acc * 131 + (uint64_t)i;
    memset(&u, 0, sizeof(u));
    if (uname(&u) != 0) {
        perror("uname");
        return 2;
    }
    printf("probe=x86_64-box64\n");
    printf("argv0=%s\n", argc > 0 ? argv[0] : "(none)");
    printf("argc=%d\n", argc);
    printf("uname.sysname=%s\n", u.sysname);
    printf("uname.machine=%s\n", u.machine);
    printf("pointer_bits=%zu\n", sizeof(void *) * 8);
    printf("endian=%s\n", (*(unsigned char *)&(uint16_t){1}) == 1 ? "little" : "big");
    printf("checksum=%016llx\n", (unsigned long long)acc);
    if (argc > 1 && strcmp(argv[1], "--fail") == 0) {
        printf("probe_rc=7\n");
        return 7;
    }
    printf("probe_rc=0\n");
    return 0;
}
