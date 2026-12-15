# T1 Q3 result (LOOPS=1800 and LOOPS=1200)

Prediction: `notes/t1-q3.md`, commit 5ac2f40 (pushed before these runs).

    make -C ../software dhrystone LOOPS=1800 BUILD=../build/loops1800
    make sim ELF=../build/loops1800/sw/mycpu/rv32i/dhrystone.elf
    make -C ../software dhrystone LOOPS=1200 BUILD=../build/loops1200
    make sim ELF=../build/loops1200/sw/mycpu/rv32i/dhrystone.elf

Output:

    Dhrystone(1.1-mc), 1800 passes
    perf: cycles 880283
    perf: instret 880282
    perf: cycles/loop 489
    perf: DMIPS/MHz*1000 1163
    cycles=913023 instret=913023

    Dhrystone(1.1-mc), 1200 passes
    perf: cycles 586883
    perf: instret 586882
    perf: cycles/loop 489
    perf: DMIPS/MHz*1000 1163
    cycles=619423 instret=619423

| LOOPS | | predicted | measured |
|---|---|---|---|
| 1800 | perf: cycles / instret | 880283 / 880282 | 880283 / 880282 |
| 1200 | perf: cycles / instret | 586883 / 586882 | 586883 / 586882 |
| both | cycles/loop, DMIPS/MHz*1000 | 489, 1163 | 489, 1163 |

Everything matched exactly.

## From the two measurements alone

    cycles per loop     b = (880283 - 586883) / 600 = 293400 / 600 = 489
    outside the loop    a = 586883 - 1200 * 489 = 83

`perf: cycles/loop` also says 489, because it prints cycles / LOOPS rounded down, which is
489 + 83/LOOPS. That is 489.05 for 1800 and 489.07 for 1200, so the 83 never shows up there.
Only the difference of two runs gives a.

The whole runs differ by 913023 - 619423 = 293600, which is 200 more than the measured regions.
Those 200 cycles are outside the region, after the second CYCLE read, when the program prints
its results. With 1800 passes the numbers printed are bigger, so printf takes a bit longer.

## Why perf: cycles - perf: instret = 1

Retire log of the 1200 build (`SIM_ARGS=+retire-log=../build/q3.log`), the reads of SimCtrl
CYCLE (0x10001008/c) and INSTRET (0x10001010/4):

    11031:mark cycle=11030 instret=11030
    11048:pc=80000044 ... mem=r:1000100c:4:00000000      CYCLE_HI
    11053:pc=80000044 ... mem=r:10001008:4:00002b2b      CYCLE_LO    = 11051
    11058:pc=80000044 ... mem=r:1000100c:4:00000000      CYCLE_HI again
    11088:pc=80000044 ... mem=r:10001014:4:00000000      INSTRET_HI
    11093:pc=80000044 ... mem=r:10001010:4:00002b53      INSTRET_LO  = 11091
    11098:pc=80000044 ... mem=r:10001014:4:00000000      INSTRET_HI again
    ...
    597931:pc=80000044 ... mem=r:1000100c:4:00000000     CYCLE_HI
    597936:pc=80000044 ... mem=r:10001008:4:00091fae     CYCLE_LO    = 597934
    597941:pc=80000044 ... mem=r:1000100c:4:00000000     CYCLE_HI again
    597970:pc=80000044 ... mem=r:10001014:4:00000000     INSTRET_HI
    597975:pc=80000044 ... mem=r:10001010:4:00091fd5     INSTRET_LO  = 597973
    597980:pc=80000044 ... mem=r:10001014:4:00000000     INSTRET_HI again
    597998:mark cycle=597996 instret=597996

Each 64-bit counter is read hi, lo, hi (to catch a carry between the halves), all by the same
`lw` at 0x80000044.

    perf: cycles  = 597934 - 11051 = 586883
    perf: instret = 597973 - 11091 = 586882

Every cycle retires exactly one instruction, but CYCLE is read first and INSTRET second. At the
start the CYCLE_LO and INSTRET_LO reads are 11093 - 11053 = 40 records apart, and at the end
597975 - 597936 = 39. So the INSTRET window starts 40 instructions after the CYCLE window and
ends only 39 after it, which makes it 1 instruction shorter. This has nothing to do with LOOPS,
so the difference is 1 in every build.
