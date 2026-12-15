# T1 Q2 result (RAM_BYTES=65536)

Prediction: `notes/t1-q2.md`, commit 5ac2f40 (pushed before this run).

    make verilator RAM_BYTES=65536
    make sim RAM_BYTES=65536 ELF=../build/sw/mycpu/rv32i/quicksort.elf SIM_ARGS=+retire-log=../build/q2.log

The stamp has `pred=T1.Q2@5ac2f40bf8`. Output:

    sim: halted: cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819
    make: *** [../sim/task.mk:184: sim] Error 69

End of q2.log:

    pc=80000038 inst=158000ef next=80000190 rd=1 val=8000003c mem=- csr=- trap=- halt=0 mip=-
    pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
    pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-
    idle 1
    end cycles=820 instret=819 halt=5

| | predicted | measured |
|---|---|---|
| what happens | faults | faults |
| last record | `pc=80000194 inst=00912a23 next=80000194 ... halt=5` | the same, word for word |
| exit code | 69 | 69 |
| cycles / instret | 818 / 818 | 820 / 819 |

## Explaining it from the log

The last record is `sw s1,20(sp)` at 0x80000194, the second instruction of `main`. A halting
record shows `mem=-`, so the address is not printed, but the record before it gives sp:
`addi sp,sp,-32` wrote 0x803fffe0, so the store goes to 0x803fffe0 + 20 = 0x803FFFF4.

sp comes from `crt0.S` (`la sp, __stack_top`, records 3 and 4: auipc gives 0x80400008, and
addi gives 0x80400000), and `__stack_top = ORIGIN(RAM) + LENGTH(RAM)` in `link.ld` with
LENGTH = 4M. With a 64 KiB RAM, that is far above the end of the RAM.

The path: Execute computes 0x803FFFF4, and MemoryAccess sends an aligned word store. DataBus
finds no window for the address, so it answers in the same cycle with an error and does not pass
the store to any device. MemoryAccess raises `fault`, haltCause reports BadAddress (5), commit
stays 0, so nothing is written, and the core halts. The harness exits with 64 + 5 = 69.

## Why my counts were off

- instret 819, not 818. I assumed the linker would shorten both `la t0` and `la t1` into one
  gp-relative `addi`. The log shows it only did that for `la t0` (record 5,
  `addi t0,gp,-2044`). `la t1` is still `auipc` + `addi` (records 6 and 7), so crt0 is 7
  instructions instead of 6: 7 + 805 (clearing 201 words of .bss) + 2 + 2 + 1 + 1 + 1 = 819.
- cycles 820, one more than instret. That is the `idle 1` line: the `halted` register goes high
  in the cycle after the halting instruction retires, and the harness stops when it sees it. So
  one more cycle passes with no record. I forgot that in the prediction.

## The fix

The two lines from the prediction, put in a copy of `link.ld`, so the other programs keep the
normal 4 MiB layout:

    $ diff runtime/link.ld ../build/link-64k.ld
    13c13
    <     RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 4M
    ---
    >     RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 64K
    84c84
    <     __heap_end = __stack_top - 64K; /* 64 KiB of stack */
    ---
    >     __heap_end = __stack_top - 16K; /* 64 KiB of stack */

    make quicksort BUILD=../build/ram64k LDFLAGS="-march=rv32i -mabi=ilp32 -nostdlib -static -T ../build/link-64k.ld -Wl,--no-warn-rwx-segments"
    make sim RAM_BYTES=65536 ELF=../build/ram64k/sw/mycpu/rv32i/quicksort.elf

    n=200 min=-8376441 max=8366059
    sorted=1 checksum=0xbbb77bac
    cycles=31237 instret=31237

It runs, and with exactly the same 31237 cycles as on the 4 MiB RAM, as predicted: only the
starting value of sp changed, not the instructions. The second line is needed because link.ld
keeps 64 KiB for the stack and checks that the program fits below it, which cannot hold when the
whole RAM is 64 KiB. (The comment on that line still says 64 KiB. I only changed the number.)
