// SPDX-License-Identifier: MIT
// quiz-arith: write the arithmetic routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); arguments and results in a0 and a1; s0 to s11 and sp must come back
// as they were; a routine may call another one of this file.
//
// Only t0-t3 and a0/a1 are used, so nothing has to be saved.
//
// mulu and qmul15 go through the multiplier 4 bits per round and stop when no bits
// are left, so a short multiplier costs few rounds. udivmod and isqrt first find,
// with a binary search of 5 (4) tests, how many result bits there are, and jump
// into a fully unrolled sequence at that bit, so only the needed steps run and
// there is no loop counter.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a, a1 = b: a * b mod 2^32
    mv      t0, a0              # a, moved 4 bits left every round
    li      a0, 0
.Lmulu_round:
    andi    t1, a1, 1
    beqz    t1, 1f
    add     a0, a0, t0
1:  andi    t1, a1, 2
    beqz    t1, 2f
    slli    t2, t0, 1           # a << 1, only made when the bit is set
    add     a0, a0, t2
2:  andi    t1, a1, 4
    beqz    t1, 3f
    slli    t2, t0, 2
    add     a0, a0, t2
3:  andi    t1, a1, 8
    beqz    t1, 4f
    slli    t2, t0, 3
    add     a0, a0, t2
4:  srli    a1, a1, 4
    slli    t0, t0, 4
    bnez    a1, .Lmulu_round    # stop as soon as the multiplier has no bits left
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a, a1 = b, both -32768..32767
    xor     t3, a0, a1          # bit 31: the sign of the product
    bgez    a0, 1f
    neg     a0, a0              # |a|
1:  bgez    a1, 2f
    neg     a1, a1              # |b|, the multiplier (the shorter one in the tests)
2:  mv      t0, a0
    lui     a0, 4               # start the sum at 0x4000, the half for the rounding
.Lq15_round:                    # |a| * |b| (at most 2^30), the same rounds as mulu
    andi    t1, a1, 1
    beqz    t1, 3f
    add     a0, a0, t0
3:  andi    t1, a1, 2
    beqz    t1, 4f
    slli    t2, t0, 1
    add     a0, a0, t2
4:  andi    t1, a1, 4
    beqz    t1, 5f
    slli    t2, t0, 2
    add     a0, a0, t2
5:  andi    t1, a1, 8
    beqz    t1, 6f
    slli    t2, t0, 3
    add     a0, a0, t2
6:  srli    a1, a1, 4
    slli    t0, t0, 4
    bnez    a1, .Lq15_round
    srli    a0, a0, 15          # (|p| + 0x4000) >> 15: rounded, a tie away from zero
    bgez    t3, 7f
    neg     a0, a0              # the sign goes back on after the rounding
7:  ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n, a1 = d != 0: n / d in a0, n % d in a1
    li      t2, 0               # quotient, one bit shifted in per step
    # Binary search for s, the highest bit of the quotient: n >> s >= d > n >> (s+1).
    # (If n < d every test fails and s = 0, whose step then leaves q = 0, r = n.)
    srli    t0, a0, 16
    bgeu    t0, a1, .Ldiv_t16_31          # n >> 16 >= d: the quotient has bit 16
    srli    t0, a0, 8
    bgeu    t0, a1, .Ldiv_t8_15          # n >> 8 >= d: the quotient has bit 8
    srli    t0, a0, 4
    bgeu    t0, a1, .Ldiv_t4_7          # n >> 4 >= d: the quotient has bit 4
    srli    t0, a0, 2
    bgeu    t0, a1, .Ldiv_t2_3          # n >> 2 >= d: the quotient has bit 2
    srli    t0, a0, 1
    bgeu    t0, a1, .Ldiv_s1          # n >> 1 >= d: the quotient has bit 1
    j       .Ldiv_s0
.Ldiv_t2_3:
    srli    t0, a0, 3
    bgeu    t0, a1, .Ldiv_s3          # n >> 3 >= d: the quotient has bit 3
    j       .Ldiv_s2
.Ldiv_t4_7:
    srli    t0, a0, 6
    bgeu    t0, a1, .Ldiv_t6_7          # n >> 6 >= d: the quotient has bit 6
    srli    t0, a0, 5
    bgeu    t0, a1, .Ldiv_s5          # n >> 5 >= d: the quotient has bit 5
    j       .Ldiv_s4
.Ldiv_t6_7:
    srli    t0, a0, 7
    bgeu    t0, a1, .Ldiv_s7          # n >> 7 >= d: the quotient has bit 7
    j       .Ldiv_s6
.Ldiv_t8_15:
    srli    t0, a0, 12
    bgeu    t0, a1, .Ldiv_t12_15          # n >> 12 >= d: the quotient has bit 12
    srli    t0, a0, 10
    bgeu    t0, a1, .Ldiv_t10_11          # n >> 10 >= d: the quotient has bit 10
    srli    t0, a0, 9
    bgeu    t0, a1, .Ldiv_s9          # n >> 9 >= d: the quotient has bit 9
    j       .Ldiv_s8
.Ldiv_t10_11:
    srli    t0, a0, 11
    bgeu    t0, a1, .Ldiv_s11          # n >> 11 >= d: the quotient has bit 11
    j       .Ldiv_s10
.Ldiv_t12_15:
    srli    t0, a0, 14
    bgeu    t0, a1, .Ldiv_t14_15          # n >> 14 >= d: the quotient has bit 14
    srli    t0, a0, 13
    bgeu    t0, a1, .Ldiv_s13          # n >> 13 >= d: the quotient has bit 13
    j       .Ldiv_s12
.Ldiv_t14_15:
    srli    t0, a0, 15
    bgeu    t0, a1, .Ldiv_s15          # n >> 15 >= d: the quotient has bit 15
    j       .Ldiv_s14
.Ldiv_t16_31:
    srli    t0, a0, 24
    bgeu    t0, a1, .Ldiv_t24_31          # n >> 24 >= d: the quotient has bit 24
    srli    t0, a0, 20
    bgeu    t0, a1, .Ldiv_t20_23          # n >> 20 >= d: the quotient has bit 20
    srli    t0, a0, 18
    bgeu    t0, a1, .Ldiv_t18_19          # n >> 18 >= d: the quotient has bit 18
    srli    t0, a0, 17
    bgeu    t0, a1, .Ldiv_s17          # n >> 17 >= d: the quotient has bit 17
    j       .Ldiv_s16
.Ldiv_t18_19:
    srli    t0, a0, 19
    bgeu    t0, a1, .Ldiv_s19          # n >> 19 >= d: the quotient has bit 19
    j       .Ldiv_s18
.Ldiv_t20_23:
    srli    t0, a0, 22
    bgeu    t0, a1, .Ldiv_t22_23          # n >> 22 >= d: the quotient has bit 22
    srli    t0, a0, 21
    bgeu    t0, a1, .Ldiv_s21          # n >> 21 >= d: the quotient has bit 21
    j       .Ldiv_s20
.Ldiv_t22_23:
    srli    t0, a0, 23
    bgeu    t0, a1, .Ldiv_s23          # n >> 23 >= d: the quotient has bit 23
    j       .Ldiv_s22
.Ldiv_t24_31:
    srli    t0, a0, 28
    bgeu    t0, a1, .Ldiv_t28_31          # n >> 28 >= d: the quotient has bit 28
    srli    t0, a0, 26
    bgeu    t0, a1, .Ldiv_t26_27          # n >> 26 >= d: the quotient has bit 26
    srli    t0, a0, 25
    bgeu    t0, a1, .Ldiv_s25          # n >> 25 >= d: the quotient has bit 25
    j       .Ldiv_s24
.Ldiv_t26_27:
    srli    t0, a0, 27
    bgeu    t0, a1, .Ldiv_s27          # n >> 27 >= d: the quotient has bit 27
    j       .Ldiv_s26
.Ldiv_t28_31:
    srli    t0, a0, 30
    bgeu    t0, a1, .Ldiv_t30_31          # n >> 30 >= d: the quotient has bit 30
    srli    t0, a0, 29
    bgeu    t0, a1, .Ldiv_s29          # n >> 29 >= d: the quotient has bit 29
    j       .Ldiv_s28
.Ldiv_t30_31:
    srli    t0, a0, 31
    bgeu    t0, a1, .Ldiv_s31          # n >> 31 >= d: the quotient has bit 31
    j       .Ldiv_s30
.Ldiv_s31:
    slli    t1, a1, 31
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s30:
    slli    t1, a1, 30
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s29:
    slli    t1, a1, 29
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s28:
    slli    t1, a1, 28
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s27:
    slli    t1, a1, 27
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s26:
    slli    t1, a1, 26
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s25:
    slli    t1, a1, 25
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s24:
    slli    t1, a1, 24
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s23:
    slli    t1, a1, 23
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s22:
    slli    t1, a1, 22
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s21:
    slli    t1, a1, 21
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s20:
    slli    t1, a1, 20
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s19:
    slli    t1, a1, 19
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s18:
    slli    t1, a1, 18
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s17:
    slli    t1, a1, 17
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s16:
    slli    t1, a1, 16
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s15:
    slli    t1, a1, 15
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s14:
    slli    t1, a1, 14
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s13:
    slli    t1, a1, 13
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s12:
    slli    t1, a1, 12
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s11:
    slli    t1, a1, 11
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s10:
    slli    t1, a1, 10
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s9:
    slli    t1, a1, 9
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s8:
    slli    t1, a1, 8
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s7:
    slli    t1, a1, 7
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s6:
    slli    t1, a1, 6
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s5:
    slli    t1, a1, 5
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s4:
    slli    t1, a1, 4
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s3:
    slli    t1, a1, 3
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s2:
    slli    t1, a1, 2
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s1:
    slli    t1, a1, 1
    slli    t2, t2, 1
    bltu    a0, t1, 1f
    sub     a0, a0, t1
    addi    t2, t2, 1
1:
.Ldiv_s0:
    slli    t2, t2, 1
    bltu    a0, a1, 1f
    sub     a0, a0, a1
    addi    t2, t2, 1
1:
    # after step 0: a0 = remainder, t2 = quotient
    mv      a1, a0
    mv      a0, t2
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = x: floor(sqrt(x)) in a0, x - root^2 in a1
    mv      a1, a0              # x, the remainder as the steps go
    li      a0, 0               # root
    # Binary search for the highest power of 4 that is <= x (4^0 for x < 4, x = 0 too),
    # then one step per power of 4 down to 4^0.
    srli    t0, a1, 16
    bnez    t0, .Lsqrt_t8_15          # x >= 4^8
    srli    t0, a1, 8
    bnez    t0, .Lsqrt_t4_7          # x >= 4^4
    srli    t0, a1, 4
    bnez    t0, .Lsqrt_t2_3          # x >= 4^2
    srli    t0, a1, 2
    bnez    t0, .Lsqrt_s1          # x >= 4^1
    j       .Lsqrt_s0
.Lsqrt_t2_3:
    srli    t0, a1, 6
    bnez    t0, .Lsqrt_s3          # x >= 4^3
    j       .Lsqrt_s2
.Lsqrt_t4_7:
    srli    t0, a1, 12
    bnez    t0, .Lsqrt_t6_7          # x >= 4^6
    srli    t0, a1, 10
    bnez    t0, .Lsqrt_s5          # x >= 4^5
    j       .Lsqrt_s4
.Lsqrt_t6_7:
    srli    t0, a1, 14
    bnez    t0, .Lsqrt_s7          # x >= 4^7
    j       .Lsqrt_s6
.Lsqrt_t8_15:
    srli    t0, a1, 24
    bnez    t0, .Lsqrt_t12_15          # x >= 4^12
    srli    t0, a1, 20
    bnez    t0, .Lsqrt_t10_11          # x >= 4^10
    srli    t0, a1, 18
    bnez    t0, .Lsqrt_s9          # x >= 4^9
    j       .Lsqrt_s8
.Lsqrt_t10_11:
    srli    t0, a1, 22
    bnez    t0, .Lsqrt_s11          # x >= 4^11
    j       .Lsqrt_s10
.Lsqrt_t12_15:
    srli    t0, a1, 28
    bnez    t0, .Lsqrt_t14_15          # x >= 4^14
    srli    t0, a1, 26
    bnez    t0, .Lsqrt_s13          # x >= 4^13
    j       .Lsqrt_s12
.Lsqrt_t14_15:
    srli    t0, a1, 30
    bnez    t0, .Lsqrt_s15          # x >= 4^15
    j       .Lsqrt_s14
.Lsqrt_s15:
    lui     t2, 0x40000           # 4^15
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s14:
    lui     t2, 0x10000           # 4^14
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s13:
    lui     t2, 0x4000           # 4^13
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s12:
    lui     t2, 0x1000           # 4^12
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s11:
    lui     t2, 0x400           # 4^11
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s10:
    lui     t2, 0x100           # 4^10
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s9:
    lui     t2, 0x40           # 4^9
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s8:
    lui     t2, 0x10           # 4^8
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s7:
    lui     t2, 0x4           # 4^7
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s6:
    lui     t2, 0x1           # 4^6
    add     t1, a0, t2
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    add     a0, a0, t2
1:
.Lsqrt_s5:
    addi    t1, a0, 1024
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 1024
1:
.Lsqrt_s4:
    addi    t1, a0, 256
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 256
1:
.Lsqrt_s3:
    addi    t1, a0, 64
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 64
1:
.Lsqrt_s2:
    addi    t1, a0, 16
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 16
1:
.Lsqrt_s1:
    addi    t1, a0, 4
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 4
1:
.Lsqrt_s0:
    addi    t1, a0, 1
    srli    a0, a0, 1
    bltu    a1, t1, 1f
    sub     a1, a1, t1
    addi    a0, a0, 1
1:
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = a, a1 = b, signed: min(a, b), with no branch
    slt     t0, a1, a0          # 1 if b < a
    neg     t0, t0              # all ones if b < a, else 0
    xor     t1, a0, a1
    and     t1, t1, t0
    xor     a0, a0, t1          # a ^ (a ^ b) = b if b < a, else a
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = v != 0: the number of leading zero bits
    # Two tests find the highest nonzero byte, then a 256-entry table gives the
    # leading zeros inside that byte.
    srli    t2, a0, 16
    beqz    t2, .Lclz_low16
    srli    t0, a0, 24
    beqz    t0, .Lclz_byte2
.Lclz_hi3:                      # byte 3 is nonzero: clz = clz8(v >> 24)
    auipc   t1, %pcrel_hi(.Lclz8)
    add     t1, t1, t0
    lbu     a0, %pcrel_lo(.Lclz_hi3)(t1)
    ret
.Lclz_byte2:                    # byte 2: v >> 16 is below 256 here
    auipc   t1, %pcrel_hi(.Lclz8)
    add     t1, t1, t2
    lbu     a0, %pcrel_lo(.Lclz_byte2)(t1)
    addi    a0, a0, 8
    ret
.Lclz_low16:
    srli    t0, a0, 8
    beqz    t0, .Lclz_byte0
.Lclz_hi1:                      # byte 1: v >> 8 is below 256 here
    auipc   t1, %pcrel_hi(.Lclz8)
    add     t1, t1, t0
    lbu     a0, %pcrel_lo(.Lclz_hi1)(t1)
    addi    a0, a0, 16
    ret
.Lclz_byte0:                    # only byte 0: v itself is below 256
    auipc   t1, %pcrel_hi(.Lclz8)
    add     t1, t1, a0
    lbu     a0, %pcrel_lo(.Lclz_byte0)(t1)
    addi    a0, a0, 24
    ret
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
.Lclz8:                         # clz8[b]: leading zeros of the byte b (entry 0 is never used)
    .byte 8,7,6,6,5,5,5,5,4,4,4,4,4,4,4,4
    .byte 3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3
    .byte 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2
    .byte 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2
    .byte 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    .byte 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    .byte 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    .byte 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
