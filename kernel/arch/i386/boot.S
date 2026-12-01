.intel_syntax noprefix

# Declare constants for the multiboot header
.set ALIGN, 1<<0 # Align loaded modules on page boundaries
.set MEMINFO, 1<<1 # Provide memory map
.set FLAGS, ALIGN | MEMINFO # This is the Multiboot 'flag' field
.set MAGIC, 0x1BADB002 # 'Magic number' lets bootloader find the header
.set CHECKSUM, -(MAGIC + FLAGS) # Checksum of above, to prove we are multiboot

# Declare constants for paging
.set P, 0x001 # Bit 1
.set RW, 0x002 # Bit 2

# Declare a header as in the Multiboot Standard
.section .multiboot
.align 4
.long MAGIC
.long FLAGS
.long CHECKSUM

# Uninitialized section
.section .bss
# Reserve a stack for the initial thread
.align 16
stack_bottom:
.skip 16384 # 16 KiB
stack_top:

# Reserving the Page Directory (PD)
.align 4096
page_directory:
.skip 4096 # 1024 entries * 4-byte PDEs
page_table_0:
.skip 4096 # 1024 entries * 4-byte PTEs

# The kernel entry point
.section .text
.global _start
.type _start, @function
_start:
    xor eax, eax
    xor ebx, ebx # Physical address 0x00000000
.fill_table:
    mov ecx, ebx
    or ecx, P | RW
    mov [page_table_0+eax*4], ecx
    add ebx, 4096 # Next 4 KiB physical page
    inc eax
    cmp eax, 1024
    jne .fill_table

    # Point PDE 0 to PT 0
    lea eax, [page_table_0]
    or eax, P | RW
    mov [page_directory+0*4], eax

    # Enable paging
    lea eax, [page_directory]
    mov cr3, eax

    mov eax, cr0
    or eax, 0x80000001
    mov cr0, eax

    lea esp, [stack_top]

    # Call the global constructors
    call _init

    # Transfer control to the main kernel
    call kernel_main

    # Hang if kernel_main unexpectedly returns
    cli
1:  hlt
    jmp 1b
.size _start, . -_start
