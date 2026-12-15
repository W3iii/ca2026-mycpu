# T1 Q1 result (UART_DIVIDER=50)

Prediction: `notes/t1-q1.md`, commit 5ac2f40 (pushed before this run).

Commands:

    make verilator UART_DIVIDER=50
    make -C ../software strings CONSOLE_UART=1 BUILD=../build/uart
    make sim UART_DIVIDER=50 ELF=../build/uart/sw/mycpu/rv32i/strings.elf SIM_ARGS="+retire-log=../build/q1-d50.log"

The stamp of the run has `pred=T1.Q1@5ac2f40bf8`. Output:

    strings: .rodata is loaded
    0: alpha (5 bytes)
    1: bravo (5 bytes)
    2: charlie (7 bytes)
    3: delta (5 bytes)
    4: echo (4 bytes)
    snprintf: alpha-echo
    checksum=0x8d1ff097
       42|42   |00042|beef|BEEF|z|%|-1234567890123|18446744073709551615
    cycles=125049 instret=125049

| | SimCtrl console | predicted, divider 50 | measured, divider 50 |
|---|---|---|---|
| cycles | 33624 | about 125045 | 125049 |
| instret | 33624 | same as cycles | 125049 |
| core waits for the UART | no | no | no (cycles == instret) |

cycles is still equal to instret, so the core never waited on the bus. The UART never held a
store, because `uart_putc` only writes TXDATA after STATUS says the FIFO has room. The run is
125049 - 33624 = 91425 instructions longer. About 232 * 12 = 2784 of those are the longer
`uart_putc` call, and the rest are trips around its polling loop.

The prediction was 4 cycles low. In my estimate I took an average for how long the polling loop
takes to notice that the FIFO has room again (0 to 6 cycles, since one trip is 7 instructions),
and that happens at three points: the start, and after each of the two long gaps (bytes 197 and
212). Being off by a few cycles at each of those adds up to the 4.

## Second divider (UART_DIVIDER=100)

Prediction: `notes/t1-q1-d100.md`, commit f7f404d (pushed before this run).

    make verilator UART_DIVIDER=100
    make sim UART_DIVIDER=100 ELF=../build/uart/sw/mycpu/rv32i/strings.elf

    cycles=231134 instret=231134

| divider | predicted | measured | difference |
|---|---|---|---|
| 50 | 125045 | 125049 | +4 |
| 100 | 231137 | 231134 | -3 |

The model itself gave 231133 for divider 100. I added the +4 from divider 50 on top, and that
made it worse: without it the prediction is off by only 1. So the 4 cycles at divider 50 were not
a fixed error of the model. They came from where the polling loop happened to be when the FIFO
got room, and that is different for every divider.

As predicted, at divider 100 the gap before byte 197 (5397 cycles) no longer starves the UART,
because 9 * 1001 = 9009 cycles of queued work covers it. Only the 20-digit number before byte 212
still does, for 16717 + 24 - 9009 = 7732 cycles. cycles is again equal to instret.

## Writing TXDATA without reading STATUS

If `uart_putc` just stored to TXDATA without polling, a store to a full FIFO would be held on the
bus by the UART until there is room (the case `T1UartSpec` tests). Then:

- instret would drop to about what the SimCtrl build needs (around 34000), since there are no
  polling loops any more;
- cycles would stay about the same (around 125000 at divider 50), because the run is still limited
  by how fast the UART sends. The waiting just moves from the polling loop into held bus cycles;
- so cycles would be much bigger than instret. The difference is the cycles in which the core
  holds a store and retires nothing (the `idle` lines of a retire log).

Whether every character still comes out depends on the core holding that store correctly:

- 1.6 (MemoryAccess): `req.valid` stays up and `done` stays low until `resp.valid`;
- 1.7 (DataBus): `core.resp.valid` has to be the UART's own `resp.valid`. With the original bug
  the core took every store as answered at once, and the bytes that did not fit were lost;
- 1.1 (InstructionFetch): the PC only moves on `commit`, so the same store is retried;
- 1.8 and 1.10: no register write and no retire record until the store really completes.
