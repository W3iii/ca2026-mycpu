# T3 Q2 result (TICK_DIVISOR=54)

Measured after the prediction (notes/t3-q2.md, commit 7d5a2c5) was pushed. The run's stamp says
`pred=T3.Q2@7d5a2c5d69`.

## Runs

    make -C 3-csr-trap verilator TICK_DIVISOR=54        -> PREDICT T3.Q2: notes/t3-q2.md at 7d5a2c5d69, pushed
    make -C 3-csr-trap sim TICK_DIVISOR=54 ELF=.../irqtrap.elf SIM_ARGS="+retire-log=.../q2-irq54.retire"
    make -C 3-csr-trap sim TICK_DIVISOR=54 ELF=.../perf.elf
    make -C 3-csr-trap sim ELF=.../perf.elf
    make -C 3-csr-trap cosim-programs TICK_DIVISOR=54

| | predicted | measured |
|---|---|---|
| irqtrap cycles | 651999 | 651999 |
| ticks 1 to 6 | 81054 + 81000k | 81054, 162054, 243054, 324054, 405054, 486054 |
| tick 7 (1st WFI wakes) | 567486 | 567486 |
| tick 8 (2nd WFI wakes) | 648486 | 648486 |
| perf: line of irqtrap | 0 of 8 | 0 of 8 |
| perf program | unchanged | 17028 / 12846 with both divisors, same output |
| cosim | passes | passes, irqtrap 489094 records in 651999 cycles |

The cycle count is exact. The six interrupts all landed on the branch of the busy-wait loop
(0x80000268), not on its `lw`. I had both cases in the prediction, and both give the same tick.

## Output

irqtrap at 54:

    checksum: 88080046
    ticks: 6
    wfi: 2 more ticks, woken at least twice
    mie: 00000000, mip.MTIP: 1, bad causes: 0
    perf: 0 of 8 ticks landed in the checksum
    cycles=651999 instret=489086

Only the `perf:` line changed (it was 6 of 8). The checksum is the same, because the interrupts
only pause it, wherever they land. `perf` prints exactly the same at both divisors: it does not
use the timer.

## Where the extra cycles come from

    cycles:  651999 - 35528 = 616471 more
    instret: 489086 - 31550 = 457536 more
    no record: 162905 - 3970 = 158935 more

The WFI waits (idle runs longer than 40 cycles):

| | divisor 1 | divisor 54 |
|---|---|---|
| 1st WFI | 28992-30476, 1485 | 486528-567485, 80958 |
| 2nd WFI | 30550-32014, 1465 | 567559-648485, 80927 |
| sum | 2950 | 161885 |

161885 - 2950 = 158935, so all the extra cycles without a record are WFI waits. The other
616471 - 158935 = 457536 are the extra instructions, and they are the busy-wait loop
`while (ticks < 6)` spinning for most of six periods of 81000 cycles. At divisor 1 it never spun,
because the six ticks came during the checksum.

So the run is now set by the timer: 8 periods of 1500 ticks at 54 cycles each, plus a fixed
start and end. At divisor 1 it was set by the work.

## Why cosim still passes

The golden model does not run a clock of its own. It takes each interrupt from the `mip` in the
records, and the value of each `mtime` load from the record of that load. So it follows the
54-run just as it follows the default one.
