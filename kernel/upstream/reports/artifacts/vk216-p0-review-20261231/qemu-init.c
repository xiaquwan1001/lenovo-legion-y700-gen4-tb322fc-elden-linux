#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/reboot.h>
#include <unistd.h>
#include <stdio.h>
#include <fcntl.h>
#include <errno.h>
int main(void) {
 struct stat st; int ret,fd;
 mkdir("/sys",0755); ret=mount("sysfs","/sys","sysfs",0,0);
 printf("P0 userspace sysfs=%d retained=%ld\n",ret, stat("/sys/firmware/initrd",&st)?-1L:(long)st.st_size);
 fd=open("/reed_solomon.ko",O_RDONLY);
 if(fd>=0){ret=syscall(SYS_finit_module,fd,"",0); printf("P0 reed_solomon=%d errno=%d\n",ret,ret?errno:0);close(fd);}
 fd=open("/ramoops.ko",O_RDONLY); if(fd>=0){puts("P0 late probe begins"); fflush(stdout); ret=syscall(SYS_finit_module,fd,"",0); printf("P0 finit_module=%d errno=%d\n",ret,ret?errno:0);}
 puts("P0 done"); fflush(stdout); reboot(RB_POWER_OFF); for (;;) pause();
}
