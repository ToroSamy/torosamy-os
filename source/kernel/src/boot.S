.section .multiboot_header
.align 8
header_start:
.long 0xe85250d6
.long 0
.long header_end - header_start
.long -(0xe85250d6 + 0 + (header_end - header_start))
.short 0
.short 0
.long 8
header_end:

.section .rodata
.align 8
gdt_start:
    .quad 0x0000000000000000
    .quad 0x00af9a000000ffff
    .quad 0x00af92000000ffff
gdt_end:

gdt_descriptor:
    .word gdt_end - gdt_start - 1
    .long gdt_start

.section .bss
.align 16
stack_bottom:
.skip 16384
stack_top:

.section .text
.code32
.global _start
.type _start, @function
_start:
    cli
    lgdt gdt_descriptor
    mov $stack_top, %esp
    call setup_page_tables
    call enable_long_mode
    ljmp $0x08, $long_mode_entry

enable_long_mode:
    mov $page_table_l4, %eax
    mov %eax, %cr3

    mov %cr4, %eax
    or $0x20, %eax
    mov %eax, %cr4

    mov $0xc0000080, %ecx
    rdmsr
    or $0x100, %eax
    wrmsr

    mov %cr0, %eax
    or $0x80000001, %eax
    mov %eax, %cr0
    ret

.code64
long_mode_entry:
    mov $stack_top, %rsp
    call kernel_main
1:
    hlt
    jmp 1b

.section .bss
.align 4096
page_table_l4:
    .skip 4096
page_table_l3:
    .skip 4096
page_table_l2:
    .skip 4096

.section .text
.code32
.type setup_page_tables, @function
setup_page_tables:
    mov $page_table_l3, %eax
    or $0x3, %eax
    mov %eax, page_table_l4

    mov $page_table_l2, %eax
    or $0x3, %eax
    mov %eax, page_table_l3

    movl $0x83, page_table_l2
    ret