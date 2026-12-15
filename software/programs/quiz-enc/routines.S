// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
//
// Only t0-t2 and the argument registers are used, so nothing has to be saved.
// A left shift drops the bits above a field (the sign extension of a negative
// immediate), so a field that ends at bit 31 needs no mask.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a4, a4, 20          # imm[11:0] -> 31:20, the bits above 11 fall off
    slli    a3, a3, 15          # rs1 -> 19:15
    slli    a1, a1, 12          # funct3 -> 14:12
    slli    a2, a2, 7           # rd -> 11:7
    or      a0, a0, a1
    or      a0, a0, a2
    or      a0, a0, a3
    or      a0, a0, a4
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    andi    t0, a3, -32         # keep imm[11:5] (and the sign bits above, they fall off below)
    or      t0, t0, a2          # put rs2 in bits 4:0
    slli    t0, t0, 20          # imm[11:5] -> 31:25, rs2 -> 24:20
    andi    t1, a3, 31          # imm[4:0]
    slli    t1, t1, 7           # -> 11:7
    or      t0, t0, t1
    slli    a1, a1, 15          # rs1 -> 19:15
    or      t0, t0, a1
    slli    a0, a0, 12          # funct3 -> 14:12
    or      t0, t0, a0
    ori     a0, t0, 0x23
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    andi    t0, a3, 0x7E0       # off[10:5]
    or      t0, t0, a2          # put rs2 in bits 4:0
    slli    t0, t0, 20          # off[10:5] -> 30:25, rs2 -> 24:20
    lui     t1, 0x80000
    and     t1, a3, t1          # off[12] is the sign of off, so it is already bit 31
    or      t0, t0, t1
    andi    t1, a3, 0x1E        # off[4:1] in bits 4:1
    srli    t2, a3, 11
    andi    t2, t2, 1           # off[11] in bit 0
    or      t1, t1, t2
    slli    t1, t1, 7           # off[4:1] -> 11:8, off[11] -> 7
    or      t0, t0, t1
    slli    a1, a1, 15          # rs1 -> 19:15
    or      t0, t0, a1
    slli    a0, a0, 12          # funct3 -> 14:12
    or      t0, t0, a0
    ori     a0, t0, 0x63
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    lui     t0, 0x800FF         # 0x800FF000: off[20] is the sign, already bit 31, and
    and     t0, a1, t0          # off[19:12] is already in 19:12
    andi    t1, a1, 0x7FE       # off[10:1] in bits 10:1
    srli    t2, a1, 11
    andi    t2, t2, 1           # off[11] in bit 0
    or      t1, t1, t2
    slli    t1, t1, 20          # off[10:1] -> 30:21, off[11] -> 20
    or      t0, t0, t1
    slli    a0, a0, 7           # rd -> 11:7
    or      t0, t0, a0
    ori     a0, t0, 0x6F
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a2, a2, 12          # imm20 -> 31:12
    slli    a1, a1, 7           # rd -> 11:7
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
