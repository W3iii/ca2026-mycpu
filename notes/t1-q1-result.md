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
