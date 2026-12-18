// SPDX-License-Identifier: MIT
// T5 Q3: two loops of 100 stores each. Loop V stores to a VGA palette
// entry (PALETTE[0], VGA_BASE + 0x40), through the VGA's MemPortSlave.
// Loop R stores to a word in RAM. The two loops are the same three
// instructions, so the difference in cycles per iteration is the
// difference between a device store and a RAM store. The loop counter t0
// is written two instructions before the loop branch reads it. Four nops
// come before each loop. main returns 0.

    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    li      a0, 0x20000040          // VGA_BASE + VGA_PALETTE, entry 0
    la      a1, ramword
    li      t1, 0x00336699
// V: store to the palette entry
    li      t0, 100
    nop
    nop
    nop
    nop
loop_v:
    addi    t0, t0, -1
st_v: sw    t1, 0(a0)
    bnez    t0, loop_v
// R: store to RAM
    li      t0, 100
    nop
    nop
    nop
    nop
loop_r:
    addi    t0, t0, -1
st_r: sw    t1, 0(a1)
    bnez    t0, loop_r
    la      a0, message
    call    puts
    li      a0, 0
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .section .rodata
message:
    .string "devstore: 100 device and 100 RAM stores"

    .data
    .balign 4
ramword:
    .word   0
