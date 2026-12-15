// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine must
// return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); arguments and results in a0 and a1; s0 to s11 and sp must come back
// as they were; a routine may call another one of this file.
//
// No routine uses an s register, so only dfs touches the stack (its frames).
// The products use the same idea as quiz-sine: a * m is the sum of a << k over the
// set bits k of m, written out bit by bit, so there is no loop and the sum is
// never shifted.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, a0 = p, a1 = o
    # 1197 = 9 * 133 and 133 = 128 + 5: three shift-and-add steps
    slli    t0, a0, 2
    add     t0, t0, a0          # 5p
    slli    t1, a0, 7
    add     t0, t0, t1          # 133p
    slli    t1, t0, 3
    add     t0, t0, t1          # 9 * 133p = 1197p
    add     a0, t0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i
    slli    t0, a0, 7
    slli    t1, a0, 1
    add     t0, t0, t1          # 130i = 128i + 2i
    lui     t1, %hi(quiz_states)
    addi    t1, t1, %lo(quiz_states)
    add     a0, t0, t1
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element a0 = element a1 (both even, so 4-byte aligned)
    lui     t2, %hi(quiz_states)
    addi    t2, t2, %lo(quiz_states)
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     t0, t0, a0
    add     t0, t0, t2          # t0: the destination
    slli    t1, a1, 7
    slli    a1, a1, 1
    add     t1, t1, a1
    add     t1, t1, t2          # t1: the source
    # 130 bytes = 32 words + 1 halfword. Eight loads, then eight stores, so that no
    # store waits on the load just before it (on the pipelines of T4 and T5).
    lw      t2, 0(t1)
    lw      t3, 4(t1)
    lw      t4, 8(t1)
    lw      t5, 12(t1)
    lw      t6, 16(t1)
    lw      a2, 20(t1)
    lw      a3, 24(t1)
    lw      a4, 28(t1)
    sw      t2, 0(t0)
    sw      t3, 4(t0)
    sw      t4, 8(t0)
    sw      t5, 12(t0)
    sw      t6, 16(t0)
    sw      a2, 20(t0)
    sw      a3, 24(t0)
    sw      a4, 28(t0)
    lw      t2, 32(t1)
    lw      t3, 36(t1)
    lw      t4, 40(t1)
    lw      t5, 44(t1)
    lw      t6, 48(t1)
    lw      a2, 52(t1)
    lw      a3, 56(t1)
    lw      a4, 60(t1)
    sw      t2, 32(t0)
    sw      t3, 36(t0)
    sw      t4, 40(t0)
    sw      t5, 44(t0)
    sw      t6, 48(t0)
    sw      a2, 52(t0)
    sw      a3, 56(t0)
    sw      a4, 60(t0)
    lw      t2, 64(t1)
    lw      t3, 68(t1)
    lw      t4, 72(t1)
    lw      t5, 76(t1)
    lw      t6, 80(t1)
    lw      a2, 84(t1)
    lw      a3, 88(t1)
    lw      a4, 92(t1)
    sw      t2, 64(t0)
    sw      t3, 68(t0)
    sw      t4, 72(t0)
    sw      t5, 76(t0)
    sw      t6, 80(t0)
    sw      a2, 84(t0)
    sw      a3, 88(t0)
    sw      a4, 92(t0)
    lw      t2, 96(t1)
    lw      t3, 100(t1)
    lw      t4, 104(t1)
    lw      t5, 108(t1)
    lw      t6, 112(t1)
    lw      a2, 116(t1)
    lw      a3, 120(t1)
    lw      a4, 124(t1)
    sw      t2, 96(t0)
    sw      t3, 100(t0)
    sw      t4, 104(t0)
    sw      t5, 108(t0)
    sw      t6, 112(t0)
    sw      a2, 116(t0)
    sw      a3, 120(t0)
    sw      a4, 124(t0)
    lh      t2, 128(t1)         # the last 2 bytes: a halfword, no byte access
    sh      t2, 128(t0)
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b mod 2^32, b from -4096 to 4096
    bgez    a1, 1f
    neg     a1, a1              # a * b = (-a) * (-b): make the multiplier |b|
    neg     a0, a0
1:  li      t0, 0
    # Binary search for the bit length of |b| (0 to 13), then the step of its top bit.
    srli    t1, a1, 6
    bnez    t1, .Lm16_t7_13          # |b| has at least 7 bits
    srli    t1, a1, 2
    bnez    t1, .Lm16_t3_6          # |b| has at least 3 bits
    bnez    a1, .Lm16_t1_2
    j       .Lm16_end
.Lm16_t1_2:
    srli    t1, a1, 1
    bnez    t1, .Lm16_b1          # |b| has at least 2 bits
    j       .Lm16_b0
.Lm16_t3_6:
    srli    t1, a1, 4
    bnez    t1, .Lm16_t5_6          # |b| has at least 5 bits
    srli    t1, a1, 3
    bnez    t1, .Lm16_b3          # |b| has at least 4 bits
    j       .Lm16_b2
.Lm16_t5_6:
    srli    t1, a1, 5
    bnez    t1, .Lm16_b5          # |b| has at least 6 bits
    j       .Lm16_b4
.Lm16_t7_13:
    srli    t1, a1, 9
    bnez    t1, .Lm16_t10_13          # |b| has at least 10 bits
    srli    t1, a1, 7
    bnez    t1, .Lm16_t8_9          # |b| has at least 8 bits
    j       .Lm16_b6
.Lm16_t8_9:
    srli    t1, a1, 8
    bnez    t1, .Lm16_b8          # |b| has at least 9 bits
    j       .Lm16_b7
.Lm16_t10_13:
    srli    t1, a1, 11
    bnez    t1, .Lm16_t12_13          # |b| has at least 12 bits
    srli    t1, a1, 10
    bnez    t1, .Lm16_b10          # |b| has at least 11 bits
    j       .Lm16_b9
.Lm16_t12_13:
    srli    t1, a1, 12
    bnez    t1, .Lm16_b12          # |b| has at least 13 bits
    j       .Lm16_b11
    # One step per bit, bit 12 down to bit 0: t0 += a0 << k if bit k of |b| is set
.Lm16_b12:
    slli    t1, a1, 19         # bit 12 to the sign
    bgez    t1, 1f
    slli    t2, a0, 12
    add     t0, t0, t2
1:
.Lm16_b11:
    slli    t1, a1, 20         # bit 11 to the sign
    bgez    t1, 1f
    slli    t2, a0, 11
    add     t0, t0, t2
1:
.Lm16_b10:
    andi    t1, a1, 1024
    beqz    t1, 1f
    slli    t2, a0, 10
    add     t0, t0, t2
1:
.Lm16_b9:
    andi    t1, a1, 512
    beqz    t1, 1f
    slli    t2, a0, 9
    add     t0, t0, t2
1:
.Lm16_b8:
    andi    t1, a1, 256
    beqz    t1, 1f
    slli    t2, a0, 8
    add     t0, t0, t2
1:
.Lm16_b7:
    andi    t1, a1, 128
    beqz    t1, 1f
    slli    t2, a0, 7
    add     t0, t0, t2
1:
.Lm16_b6:
    andi    t1, a1, 64
    beqz    t1, 1f
    slli    t2, a0, 6
    add     t0, t0, t2
1:
.Lm16_b5:
    andi    t1, a1, 32
    beqz    t1, 1f
    slli    t2, a0, 5
    add     t0, t0, t2
1:
.Lm16_b4:
    andi    t1, a1, 16
    beqz    t1, 1f
    slli    t2, a0, 4
    add     t0, t0, t2
1:
.Lm16_b3:
    andi    t1, a1, 8
    beqz    t1, 1f
    slli    t2, a0, 3
    add     t0, t0, t2
1:
.Lm16_b2:
    andi    t1, a1, 4
    beqz    t1, 1f
    slli    t2, a0, 2
    add     t0, t0, t2
1:
.Lm16_b1:
    andi    t1, a1, 2
    beqz    t1, 1f
    slli    t2, a0, 1
    add     t0, t0, t2
1:
.Lm16_b0:
    andi    t1, a1, 1
    beqz    t1, 1f
    add     t0, t0, a0
1:
.Lm16_end:
    mv      a0, t0
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = net(u), u = a0 in Q4.12, a1 = the 58 halfwords
    # p[24] = B2 at byte 48, TAB at byte 50; W[j] at 2j, B[j] at 16 + 2j, V[j] at 32 + 2j
    lh      a2, 48(a1)
    slli    a2, a2, 12          # acc = B2 * 4096
    addi    a3, a1, 50          # TAB
    mv      a5, a1              # &W[j]
    addi    a6, a1, 16          # &W[8]: the end
.Lnet_neuron:
    lh      t0, 0(a5)           # W[j]
    li      t1, 0
    # W[j] * u: u (0 to 4096) is the multiplier, bits 0 to 12
    andi    t2, a0, 1
    beqz    t2, 1f
    add     t1, t1, t0
1:
    andi    t2, a0, 2
    beqz    t2, 1f
    slli    t3, t0, 1
    add     t1, t1, t3
1:
    andi    t2, a0, 4
    beqz    t2, 1f
    slli    t3, t0, 2
    add     t1, t1, t3
1:
    andi    t2, a0, 8
    beqz    t2, 1f
    slli    t3, t0, 3
    add     t1, t1, t3
1:
    andi    t2, a0, 16
    beqz    t2, 1f
    slli    t3, t0, 4
    add     t1, t1, t3
1:
    andi    t2, a0, 32
    beqz    t2, 1f
    slli    t3, t0, 5
    add     t1, t1, t3
1:
    andi    t2, a0, 64
    beqz    t2, 1f
    slli    t3, t0, 6
    add     t1, t1, t3
1:
    andi    t2, a0, 128
    beqz    t2, 1f
    slli    t3, t0, 7
    add     t1, t1, t3
1:
    andi    t2, a0, 256
    beqz    t2, 1f
    slli    t3, t0, 8
    add     t1, t1, t3
1:
    andi    t2, a0, 512
    beqz    t2, 1f
    slli    t3, t0, 9
    add     t1, t1, t3
1:
    andi    t2, a0, 1024
    beqz    t2, 1f
    slli    t3, t0, 10
    add     t1, t1, t3
1:
    slli    t2, a0, 20         # bit 11 to the sign
    bgez    t2, 1f
    slli    t3, t0, 11
    add     t1, t1, t3
1:
    slli    t2, a0, 19         # bit 12 to the sign
    bgez    t2, 1f
    slli    t3, t0, 12
    add     t1, t1, t3
1:
    srai    t1, t1, 12          # (W[j] * u) >> 12, rounding toward minus infinity
    lh      t2, 16(a5)
    add     t1, t1, t2          # z = ... + B[j]
    # act(z): t = clamp(z + 16384, 0, 32767), i = t >> 10, f = t & 1023
    lui     t2, 4
    add     t1, t1, t2          # z + 16384
    bgez    t1, 2f
    li      t1, 0
2:  lui     t2, 8               # 32768
    bltu    t1, t2, 3f
    addi    t1, t2, -1          # 32767
3:  srli    t2, t1, 10          # i
    andi    t1, t1, 1023        # f
    slli    t2, t2, 1
    add     t2, t2, a3
    lh      t4, 0(t2)           # TAB[i]
    lh      t5, 2(t2)           # TAB[i+1]
    sub     t5, t5, t4          # TAB[i+1] - TAB[i], signed
    li      t6, 0
    # (TAB[i+1] - TAB[i]) * f: f (0 to 1023) is the multiplier, bits 0 to 9
    andi    t2, t1, 1
    beqz    t2, 1f
    add     t6, t6, t5
1:
    andi    t2, t1, 2
    beqz    t2, 1f
    slli    t3, t5, 1
    add     t6, t6, t3
1:
    andi    t2, t1, 4
    beqz    t2, 1f
    slli    t3, t5, 2
    add     t6, t6, t3
1:
    andi    t2, t1, 8
    beqz    t2, 1f
    slli    t3, t5, 3
    add     t6, t6, t3
1:
    andi    t2, t1, 16
    beqz    t2, 1f
    slli    t3, t5, 4
    add     t6, t6, t3
1:
    andi    t2, t1, 32
    beqz    t2, 1f
    slli    t3, t5, 5
    add     t6, t6, t3
1:
    andi    t2, t1, 64
    beqz    t2, 1f
    slli    t3, t5, 6
    add     t6, t6, t3
1:
    andi    t2, t1, 128
    beqz    t2, 1f
    slli    t3, t5, 7
    add     t6, t6, t3
1:
    andi    t2, t1, 256
    beqz    t2, 1f
    slli    t3, t5, 8
    add     t6, t6, t3
1:
    andi    t2, t1, 512
    beqz    t2, 1f
    slli    t3, t5, 9
    add     t6, t6, t3
1:
    srai    t6, t6, 10
    add     t4, t4, t6          # act = TAB[i] + ((diff * f) >> 10), |act| <= 4096
    lh      t5, 32(a5)          # V[j]
    bgez    t4, 4f
    neg     t4, t4              # V * act = (-V) * (-act): make the multiplier |act|
    neg     t5, t5
4:
    # acc += V[j] * act: |act| (0 to 4096) is the multiplier, bits 0 to 12
    andi    t2, t4, 1
    beqz    t2, 1f
    add     a2, a2, t5
1:
    andi    t2, t4, 2
    beqz    t2, 1f
    slli    t3, t5, 1
    add     a2, a2, t3
1:
    andi    t2, t4, 4
    beqz    t2, 1f
    slli    t3, t5, 2
    add     a2, a2, t3
1:
    andi    t2, t4, 8
    beqz    t2, 1f
    slli    t3, t5, 3
    add     a2, a2, t3
1:
    andi    t2, t4, 16
    beqz    t2, 1f
    slli    t3, t5, 4
    add     a2, a2, t3
1:
    andi    t2, t4, 32
    beqz    t2, 1f
    slli    t3, t5, 5
    add     a2, a2, t3
1:
    andi    t2, t4, 64
    beqz    t2, 1f
    slli    t3, t5, 6
    add     a2, a2, t3
1:
    andi    t2, t4, 128
    beqz    t2, 1f
    slli    t3, t5, 7
    add     a2, a2, t3
1:
    andi    t2, t4, 256
    beqz    t2, 1f
    slli    t3, t5, 8
    add     a2, a2, t3
1:
    andi    t2, t4, 512
    beqz    t2, 1f
    slli    t3, t5, 9
    add     a2, a2, t3
1:
    andi    t2, t4, 1024
    beqz    t2, 1f
    slli    t3, t5, 10
    add     a2, a2, t3
1:
    slli    t2, t4, 20         # bit 11 to the sign
    bgez    t2, 1f
    slli    t3, t5, 11
    add     a2, a2, t3
1:
    slli    t2, t4, 19         # bit 12 to the sign
    bgez    t2, 1f
    slli    t3, t5, 12
    add     a2, a2, t3
1:
    addi    a5, a5, 2
    bne     a5, a6, .Lnet_neuron
    srai    a0, a2, 12
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), a0 = n, a1 = x
    # The sum is passed down in a2, so a level only has ra to keep across its call:
    # a 16-byte frame per level, with ra in its lowest word.
    li      a2, 0
.Ldfs_level:
    xor     t0, a1, a0
    add     a2, a2, t0          # + (x ^ n)
    beqz    a0, .Ldfs_bottom
    addi    sp, sp, -16
    sw      ra, 0(sp)
    addi    a0, a0, -1
    jal     ra, .Ldfs_level     # one call for each level down to 0
    lw      ra, 0(sp)
    addi    sp, sp, 16
    ret
.Ldfs_bottom:
    mv      a0, a2              # the whole sum, returned up through every level
    ret
    .size quiz_dfs, .-quiz_dfs
