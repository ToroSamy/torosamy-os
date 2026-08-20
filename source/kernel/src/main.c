#include "kernel.h"

static volatile unsigned short *const vga = (unsigned short *)0xb8000;

void kernel_main(void)
{
    const char message[] = "torosamy kernel: entered 64-bit C";

    for (unsigned long index = 0; message[index] != '\0'; ++index) {
        vga[index] = (unsigned short)message[index] | 0x0700;
    }

    for (;;) {
        __asm__ volatile ("hlt");
    }
}