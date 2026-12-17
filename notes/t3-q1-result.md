# T3 Q1 result (irqdiv, PERIOD 2000)

Measured after the prediction (notes/t3-q1.md, commit 1bf71c8, 19:03:34) was pushed. The retire
log was written at 19:04:05.

    make -C 3-csr-trap sim ELF=.../irqdiv.elf SIM_ARGS="+retire-log=.../q1-irqdiv.retire"

    checksum: a9e88918
    ticks: 6
    wfi: 2 more ticks, woken at least twice
    mie: 00000000, mip.MTIP: 1, bad causes: 0
    perf: 6 of 8 ticks landed in the checksum
    cycles=144611 instret=37550

## The interrupts

| interrupt | predicted cycle | measured cycle | lands on | idle cycles before it |
|---|---|---|---|---|
| 1 | 2055 | 2054 | `divu` 0x80000240 | 34 |
| 2 | 4094 | 4093 | `srli` 0x80000244 | 0 |
| 3 | 6133 | 6132 | `divu` 0x80000240 | 25 |
| 4 | 8172 | 8171 | `srli` | 0 |
| 5 | 10211 | 10210 | `divu` | 25 |
| 6 | 12250 | 12249 | `srli` | 0 |
| 7 | | 139063 | `0x800002ec`, after the 1st WFI | 0 |
| 8 | | 141101 | `0x800002ec`, after the 2nd WFI | 0 |

The landing pattern is exactly the predicted one. Every cycle is one too early: the first `mtime`
read is in cycle 54 here, not 55 as in irqtrap. The landing points do not move, because I counted
them from the start of the loop, which moves by the same one cycle.

The cycle in which `mtime` reached `mtimecmp` is the cycle of the interrupt record: the
interrupt is taken in that same cycle (3.9).

## Interrupt 1, on a division

    [cycle 2018] pc=80000238 inst=00d585b3 ...                      add
    [cycle 2019] pc=8000023c inst=011787b3 ...                      add
    [cycles 2020-2053] idle 34                                      the divu runs
    [cycle 2054] pc=80000240 inst=00000000 ... trap=80000007:00000000   interrupt, divu killed
    [cycle 2055] pc=80000044 inst=fc010113 ...                      handler
    ...
    [cycle 2122] pc=800000d0 inst=30200073 next=80000240 ...        mret, back to the divu
    [cycles 2123-2156] idle 34                                      the divu again, from the start
    [cycle 2157] pc=80000240 inst=02e7d633 ... val=03de3a9e         now it retires

The division had run all 34 of its cycles (2020-2053), and the interrupt came in cycle 2054, the
cycle in which the divider would have answered. All 34 were lost. After the `mret` it took the
full 34 + 1 cycles again (2123-2157). Interrupts 3 and 5 came 25 cycles into a division, and lost
25 each.

## cycles - instret

    cycles - instret = 144611 - 37550 = 107061       (predicted 107061)

Idle runs in the log:

    3031 idle 34
       2 idle 25
       1 idle 1984
       1 idle 1965

| what | count | cycles |
|---|---|---|
| divisions that finished | 3030 (3000 in the loop, 30 in printf) | 3030 x 34 = 103020 |
| interrupted divisions | 1 after 34 cycles, 2 after 25 | 34 + 25 + 25 = 84 |
| WFI waits | 2 | 1984 + 1965 = 3949 |
| traps (interrupts) | 8 | 8 |
| total | | 107061 |

The 3031 runs of 34 are the 3030 finished divisions plus interrupt 1's killed one. The sum is
exact, and both WFI waits are exactly as predicted.
