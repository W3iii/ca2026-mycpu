// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I assembly.
// The contracts are in quiz-sine.h; the checks in main.c say what each routine must
// return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); arguments and results in a0 and a1; s0 to s11 and sp must come back
// as they were; a routine may call another one of this file.
//
// Only t0-t3 and a0-a2 are used, so nothing has to be saved.
//
// The multiplications use one idea: a * m is the sum of a << k over the set bits k
// of m, and the sum can be taken in any order. So each bit is one test and, only
// when the bit is set, one shift and one add, written out bit by bit with no loop.
// Bit k is tested with `andi` (k <= 10) or by shifting it to the sign (k >= 11).

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    srli    t0, a0, 16
    andi    t0, t0, 1           # the lowest bit of the half that is kept
    add     a0, a0, t0
    lui     t1, 8
    addi    t1, t1, -1          # 0x7FFF
    add     a0, a0, t1          # + 0x7FFF + lsb: round to nearest, a tie to even
    srli    a0, a0, 16          # a carry out of the fraction raises the exponent
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    srli    a1, a0, 11
    andi    a1, a1, 1           # neg: the half-turn bit
    andi    a0, a0, 0x7FF       # p = angle mod 2Q (also right for a negative angle)
    li      t0, 1024
    bleu    a0, t0, 1f          # p <= Q: r = p
    neg     a0, a0
    andi    a0, a0, 0x7FF       # p > Q: r = 2Q - p, which is (-p) mod 2Q
1:  ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    bgeu    a0, a1, 1f          # make a1 the smaller one: it is the multiplier
    mv      t2, a0
    mv      a0, a1
    mv      a1, t2
1:  li      t0, 0               # the sum
    # Binary search for the bit length L of the multiplier, then jump to the step of
    # its highest bit, L - 1, and go down to bit 0 (L = 0: the product is 0).
    srli    t1, a1, 7
    bnez    t1, .Lmq_t8_16          # the multiplier has at least 8 bits
    srli    t1, a1, 3
    bnez    t1, .Lmq_t4_7          # the multiplier has at least 4 bits
    srli    t1, a1, 1
    bnez    t1, .Lmq_t2_3          # the multiplier has at least 2 bits
    bnez    a1, .Lmq_b0
    j       .Lmq_end
.Lmq_t2_3:
    srli    t1, a1, 2
    bnez    t1, .Lmq_b2          # the multiplier has at least 3 bits
    j       .Lmq_b1
.Lmq_t4_7:
    srli    t1, a1, 5
    bnez    t1, .Lmq_t6_7          # the multiplier has at least 6 bits
    srli    t1, a1, 4
    bnez    t1, .Lmq_b4          # the multiplier has at least 5 bits
    j       .Lmq_b3
.Lmq_t6_7:
    srli    t1, a1, 6
    bnez    t1, .Lmq_b6          # the multiplier has at least 7 bits
    j       .Lmq_b5
.Lmq_t8_16:
    srli    t1, a1, 11
    bnez    t1, .Lmq_t12_16          # the multiplier has at least 12 bits
    srli    t1, a1, 9
    bnez    t1, .Lmq_t10_11          # the multiplier has at least 10 bits
    srli    t1, a1, 8
    bnez    t1, .Lmq_b8          # the multiplier has at least 9 bits
    j       .Lmq_b7
.Lmq_t10_11:
    srli    t1, a1, 10
    bnez    t1, .Lmq_b10          # the multiplier has at least 11 bits
    j       .Lmq_b9
.Lmq_t12_16:
    srli    t1, a1, 13
    bnez    t1, .Lmq_t14_16          # the multiplier has at least 14 bits
    srli    t1, a1, 12
    bnez    t1, .Lmq_b12          # the multiplier has at least 13 bits
    j       .Lmq_b11
.Lmq_t14_16:
    srli    t1, a1, 14
    bnez    t1, .Lmq_t15_16          # the multiplier has at least 15 bits
    j       .Lmq_b13
.Lmq_t15_16:
    srli    t1, a1, 15
    bnez    t1, .Lmq_b15          # the multiplier has at least 16 bits
    j       .Lmq_b14
    # One step per bit, from bit 15 down to bit 0: t0 += a0 << k if bit k of a1 is set
.Lmq_b15:
    slli    t1, a1, 16         # bit 15 to the sign
    bgez    t1, 1f
    slli    t2, a0, 15
    add     t0, t0, t2
1:
.Lmq_b14:
    slli    t1, a1, 17         # bit 14 to the sign
    bgez    t1, 1f
    slli    t2, a0, 14
    add     t0, t0, t2
1:
.Lmq_b13:
    slli    t1, a1, 18         # bit 13 to the sign
    bgez    t1, 1f
    slli    t2, a0, 13
    add     t0, t0, t2
1:
.Lmq_b12:
    slli    t1, a1, 19         # bit 12 to the sign
    bgez    t1, 1f
    slli    t2, a0, 12
    add     t0, t0, t2
1:
.Lmq_b11:
    slli    t1, a1, 20         # bit 11 to the sign
    bgez    t1, 1f
    slli    t2, a0, 11
    add     t0, t0, t2
1:
.Lmq_b10:
    andi    t1, a1, 1024
    beqz    t1, 1f
    slli    t2, a0, 10
    add     t0, t0, t2
1:
.Lmq_b9:
    andi    t1, a1, 512
    beqz    t1, 1f
    slli    t2, a0, 9
    add     t0, t0, t2
1:
.Lmq_b8:
    andi    t1, a1, 256
    beqz    t1, 1f
    slli    t2, a0, 8
    add     t0, t0, t2
1:
.Lmq_b7:
    andi    t1, a1, 128
    beqz    t1, 1f
    slli    t2, a0, 7
    add     t0, t0, t2
1:
.Lmq_b6:
    andi    t1, a1, 64
    beqz    t1, 1f
    slli    t2, a0, 6
    add     t0, t0, t2
1:
.Lmq_b5:
    andi    t1, a1, 32
    beqz    t1, 1f
    slli    t2, a0, 5
    add     t0, t0, t2
1:
.Lmq_b4:
    andi    t1, a1, 16
    beqz    t1, 1f
    slli    t2, a0, 4
    add     t0, t0, t2
1:
.Lmq_b3:
    andi    t1, a1, 8
    beqz    t1, 1f
    slli    t2, a0, 3
    add     t0, t0, t2
1:
.Lmq_b2:
    andi    t1, a1, 4
    beqz    t1, 1f
    slli    t2, a0, 2
    add     t0, t0, t2
1:
.Lmq_b1:
    andi    t1, a1, 2
    beqz    t1, 1f
    slli    t2, a0, 1
    add     t0, t0, t2
1:
.Lmq_b0:
    andi    t1, a1, 1
    beqz    t1, 1f
    add     t0, t0, a0
1:
.Lmq_end:
    srli    a0, t0, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    # A = 51421 (given). A - B + C = 2^15 and A - 3B + 5C = 0 give
    #   B - C = 18653 and 3B - 5C = 51421, so C = 2269 and B = 20922.
    # u = x << 5, so each product with u can be done with x (11 bits) instead:
    #   u2 = (u * u) >> 15 = (x * x) >> 5,  p = (u * t) >> 15 = (x * t) >> 10.
    mv      a1, a0              # x, used again at the end
    li      t0, 0
    # x * x: x has at most 11 bits (bits 0 to 10)
    andi    t1, a1, 1
    beqz    t1, 1f
    add     t0, t0, a1
1:
    andi    t1, a1, 2
    beqz    t1, 1f
    slli    t3, a1, 1
    add     t0, t0, t3
1:
    andi    t1, a1, 4
    beqz    t1, 1f
    slli    t3, a1, 2
    add     t0, t0, t3
1:
    andi    t1, a1, 8
    beqz    t1, 1f
    slli    t3, a1, 3
    add     t0, t0, t3
1:
    andi    t1, a1, 16
    beqz    t1, 1f
    slli    t3, a1, 4
    add     t0, t0, t3
1:
    andi    t1, a1, 32
    beqz    t1, 1f
    slli    t3, a1, 5
    add     t0, t0, t3
1:
    andi    t1, a1, 64
    beqz    t1, 1f
    slli    t3, a1, 6
    add     t0, t0, t3
1:
    andi    t1, a1, 128
    beqz    t1, 1f
    slli    t3, a1, 7
    add     t0, t0, t3
1:
    andi    t1, a1, 256
    beqz    t1, 1f
    slli    t3, a1, 8
    add     t0, t0, t3
1:
    andi    t1, a1, 512
    beqz    t1, 1f
    slli    t3, a1, 9
    add     t0, t0, t3
1:
    andi    t1, a1, 1024
    beqz    t1, 1f
    slli    t3, a1, 10
    add     t0, t0, t3
1:
    srli    t0, t0, 5           # u2 = (x * x) >> 5, 0 to 32768
    # C * u2 with C = 2269 = 2048 + 256 - 32 - 4 + 1, five terms instead of a multiply
    slli    t1, t0, 11
    slli    t2, t0, 8
    add     t1, t1, t2
    slli    t2, t0, 5
    sub     t1, t1, t2
    slli    t2, t0, 2
    sub     t1, t1, t2
    add     t1, t1, t0
    srli    t1, t1, 15          # (C * u2) >> 15
    lui     t2, 5
    addi    t2, t2, 442         # B = 20922
    sub     t2, t2, t1          # t = B - ((C * u2) >> 15), 18653 to 20922: 15 bits
    li      a2, 0
    # u2 * t: t is the multiplier, bits 0 to 14
    andi    t1, t2, 1
    beqz    t1, 1f
    add     a2, a2, t0
1:
    andi    t1, t2, 2
    beqz    t1, 1f
    slli    t3, t0, 1
    add     a2, a2, t3
1:
    andi    t1, t2, 4
    beqz    t1, 1f
    slli    t3, t0, 2
    add     a2, a2, t3
1:
    andi    t1, t2, 8
    beqz    t1, 1f
    slli    t3, t0, 3
    add     a2, a2, t3
1:
    andi    t1, t2, 16
    beqz    t1, 1f
    slli    t3, t0, 4
    add     a2, a2, t3
1:
    andi    t1, t2, 32
    beqz    t1, 1f
    slli    t3, t0, 5
    add     a2, a2, t3
1:
    andi    t1, t2, 64
    beqz    t1, 1f
    slli    t3, t0, 6
    add     a2, a2, t3
1:
    andi    t1, t2, 128
    beqz    t1, 1f
    slli    t3, t0, 7
    add     a2, a2, t3
1:
    andi    t1, t2, 256
    beqz    t1, 1f
    slli    t3, t0, 8
    add     a2, a2, t3
1:
    andi    t1, t2, 512
    beqz    t1, 1f
    slli    t3, t0, 9
    add     a2, a2, t3
1:
    andi    t1, t2, 1024
    beqz    t1, 1f
    slli    t3, t0, 10
    add     a2, a2, t3
1:
    slli    t1, t2, 20         # bit 11 to the sign
    bgez    t1, 1f
    slli    t3, t0, 11
    add     a2, a2, t3
1:
    slli    t1, t2, 19         # bit 12 to the sign
    bgez    t1, 1f
    slli    t3, t0, 12
    add     a2, a2, t3
1:
    slli    t1, t2, 18         # bit 13 to the sign
    bgez    t1, 1f
    slli    t3, t0, 13
    add     a2, a2, t3
1:
    slli    t1, t2, 17         # bit 14 to the sign
    bgez    t1, 1f
    slli    t3, t0, 14
    add     a2, a2, t3
1:
    srli    a2, a2, 15          # (u2 * t) >> 15
    lui     t2, 13
    addi    t2, t2, -1827       # A = 51421
    sub     t2, t2, a2          # t = A - ((u2 * t) >> 15)
    li      a0, 0
    # x * t: x is the multiplier, bits 0 to 10
    andi    t1, a1, 1
    beqz    t1, 1f
    add     a0, a0, t2
1:
    andi    t1, a1, 2
    beqz    t1, 1f
    slli    t3, t2, 1
    add     a0, a0, t3
1:
    andi    t1, a1, 4
    beqz    t1, 1f
    slli    t3, t2, 2
    add     a0, a0, t3
1:
    andi    t1, a1, 8
    beqz    t1, 1f
    slli    t3, t2, 3
    add     a0, a0, t3
1:
    andi    t1, a1, 16
    beqz    t1, 1f
    slli    t3, t2, 4
    add     a0, a0, t3
1:
    andi    t1, a1, 32
    beqz    t1, 1f
    slli    t3, t2, 5
    add     a0, a0, t3
1:
    andi    t1, a1, 64
    beqz    t1, 1f
    slli    t3, t2, 6
    add     a0, a0, t3
1:
    andi    t1, a1, 128
    beqz    t1, 1f
    slli    t3, t2, 7
    add     a0, a0, t3
1:
    andi    t1, a1, 256
    beqz    t1, 1f
    slli    t3, t2, 8
    add     a0, a0, t3
1:
    andi    t1, a1, 512
    beqz    t1, 1f
    slli    t3, t2, 9
    add     a0, a0, t3
1:
    andi    t1, a1, 1024
    beqz    t1, 1f
    slli    t3, t2, 10
    add     a0, a0, t3
1:
    srli    a0, a0, 10          # p = (u * t) >> 15 = (x * t) >> 10
    ret
    .size quiz_sinq, .-quiz_sinq
