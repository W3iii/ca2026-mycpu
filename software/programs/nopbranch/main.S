// SPDX-License-Identifier: MIT
// T4 Q2: the sequence ALU-nop-nop-branch (add a1, t1, t1; nop; nop;
// beq a1, zero, n) in a loop. Loop A runs it 100 times with the branch not
// taken (t1 = 7), loop B 100 times with it taken (t1 = 0; its target is the
// next instruction, so only the flush shows). Loop C runs ALU-nop-branch
// (one nop) 100 times to compare: on Stall its branch waits in ID.
// The loop counter t0 is written at least four instructions before the
// loop branch reads it, and four nops come before each loop, so the loops
// add no stall of their own. main returns 0.

    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
// A: ALU-nop-nop-branch, not taken
    li      t1, 7
    li      t0, 100
    nop
    nop
    nop
    nop
loop_a:
    addi    t0, t0, -1
    add     a1, t1, t1
    nop
    nop
c_a: beq    a1, zero, n_a
n_a: bnez   t0, loop_a
// B: ALU-nop-nop-branch, taken
    li      t1, 0
    li      t0, 100
    nop
    nop
    nop
    nop
loop_b:
    addi    t0, t0, -1
    add     a1, t1, t1
    nop
    nop
c_b: beq    a1, zero, n_b
n_b: bnez   t0, loop_b
// C: ALU-nop-branch, not taken (to compare)
    li      t1, 7
    li      t0, 100
    nop
    nop
    nop
    nop
loop_c:
    addi    t0, t0, -1
    add     a1, t1, t1
    nop
c_c: beq    a1, zero, n_c
n_c: bnez   t0, loop_c
    la      a0, message
    call    puts
    li      a0, 0
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .section .rodata
message:
    .string "nopbranch: 3 loops of 100"
