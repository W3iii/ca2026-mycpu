// SPDX-License-Identifier: MIT
// T4 Q3: a loop that reads mhpmcounter7 with csrr in every iteration, and
// uses the value in the next instruction. mhpmevent7 selects event 8
// ("other"), so each value read is the number of "other" cycles since the
// counter was cleared, and two reads one iteration apart differ by the
// "other" cycles of that iteration. The loop counter t0 is written three
// instructions before the loop branch reads it, so the branch adds no stall.
// main returns 0.
// Every program is built for every ARCH (also without Zicsr, where this one
// is never run): its CSR instructions are assembled with Zicsr enabled
// locally, as irqdiv and hpmgcd do.

    .text
    .option push
    .option arch, +zicsr
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    li      t1, 8
    csrw    mhpmevent7, t1
    csrw    mhpmcounter7, zero
    csrw    mcountinhibit, zero
    li      t0, 100
    li      a2, 0
    nop
    nop
    nop
    nop
loop:
    addi    t0, t0, -1
read: csrr  a1, mhpmcounter7
use: add    a2, a2, a1
back:
    bnez    t0, loop
    la      a0, message
    call    puts
    li      a0, 0
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main
    .option pop

    .section .rodata
message:
    .string "csrloop: 100 reads"
