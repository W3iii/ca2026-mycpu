# T2 Q2 result (Dhrystone LOOPS=1600, 34-cycle model)

Measured after the prediction (notes/t2-q2.md) was pushed.

## Runs

    make -C software dhrystone LOOPS=1600 ARCH=rv32i  BUILD=../build/q2
    make -C software dhrystone LOOPS=1600 ARCH=rv32im BUILD=../build/q2
    make -C 2-rv32im sim ELF=.../build/q2/sw/mycpu/<arch>/dhrystone.elf SIM_ARGS="+retire-log=..."

| | perf: cycles | perf: instret | harness cycles | harness instret |
|---|---|---|---|---|
| rv32i  | 782483 | 782482 | 815119 | 815119 |
| rv32im | 777683 | 777682 | 806719 | 805291 |

Both print check: PASS. The rv32im run has 42 `idle 34` lines: 805291 + 42 * 34 = 806719.

## Prediction vs. result

| | predicted | measured |
|---|---|---|
| rv32i perf: cycles | 782483 | 782483 |
| rv32im perf: cycles | 777683 | 777683 |
| rv32im harness | 806997 / 805297, 50 divisions | 806719 / 805291, 42 divisions |
| rv32i harness | about 814850 | 815119 |

The timed loop was exact. The harness part was off. I assumed "1600 passes" and 1610 would each
cost one more digit with 2 divisions. But those are printed with `%ld`, and that path does not
use the divider at all. Only the `%llu` path does: the four perf numbers, 6 + 6 + 3 + 4 = 19
digits, which is the same for 500 and 1600. Division PCs in the two runs:

| where | LOOPS=500 | LOOPS=1600 |
|---|---|---|
| printf `%llu` digits (remu + divu) | 19 + 19 | 19 + 19 |
| inside `__udivdi3` | 8 | 4 |
| total | 46 | 42 |

So the 4 extra divisions I added were wrong, and `__udivdi3` (the 64-bit divisions for
cycles/loop and DMIPS) ran 4 fewer. Its path depends on the values. Together that is
8 * 34 = 272 cycles, plus 6 instructions, which is exactly the rv32im miss (806997 - 806719 =
278). The rv32i guess was only a rough +250 for software division with other values. It was 269
too low, and I did not break that down further.

## One division vs. libgcc

The first division in the rv32im log:

    800012a4  lw a0 <- 0x000bddd3      (777683, the perf cycles value)
    800016ec  li s3 <- 10              (the base)
    idle 34
    80001308  remu a5, a0, s3  -> 3

So the operands are 777683 % 10, and the divider takes 34 + 1 = 35 cycles.

On rv32i the same step (the last digit of perf cycles) is `__umodsi3(782483, 10)`, because the
rv32i build has its own cycle count. libgcc's `__udivsi3` (checked in the .dis) shifts the
divisor up to the dividend, k times at 4 instructions each, then does k + 1 subtract steps at 4
instructions each (6 when it subtracts):

    __udivsi3 = 12 + 8k + 2 * (ones in the quotient),  __umodsi3 = that + 4

For 782483 / 10: k = 17, quotient 78248 has 7 ones, so 12 + 136 + 14 = 162, and 166 for
`__umodsi3`. The log has exactly two `__umodsi3` calls of 166 records, for the perf cycles and
instret values (782483 and 782482 have the same quotient). That is almost 5 times the 35 cycles
of the divider.

The formula holds exactly on another call I checked: `__umodsi3(1600, 10)` (a0 = 0x640,
a1 = 10, from "1600 passes") is 84 records, and 12 + 8 * 8 + 2 * 2 + 4 = 84.

## When libgcc is faster

Number of records per `__umodsi3` call in the whole rv32i run (records: calls):

    16: 20   26: 5   42: 1   44: 2   46: 2   50: 1   54: 1   58: 1   68: 1
    80: 3    84: 1   86: 1   100: 1  106: 2  114: 1  132: 2  166: 2

The 25 calls with 16 or 26 records are faster than the divider. 16 is a value below 10, for
example 7 % 10: no shift, quotient 0. 26 is a value from 10 to 19: one shift, quotient 1. So a
pair like (7, 10) is computed by libgcc in 16 instructions, but the divider always needs 35
cycles.

What decides it is the length of the quotient, about the bit length of the dividend minus that
of the divisor. libgcc costs about 8 instructions per quotient bit and the divider a fixed 34
cycles. So libgcc wins only when the quotient is about 2 bits or less.
