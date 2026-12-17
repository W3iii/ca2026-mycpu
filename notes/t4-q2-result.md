# T4 Q2 result (SEQUENCE ALU-nop-nop-branch)

Prediction: `notes/t4-q2.md`, commit 9d95108 (the program is 59c5ae5), pushed before these runs.

```
E=build/sw/mycpu/rv32im_zicsr
make -C 4-pipeline sim VARIANT=<v> ELF=$PWD/$E/nopbranch.elf SIM_ARGS="+retire-log=$PWD/build/q2-<v>.retire"
awk -f build/q2.awk $E/nopbranch.dis build/q2-<v>.retire | sort
```

`build/q2.awk` reads the loop labels from the disassembly, then counts the records of each loop,
the cycles from its first `addi` to its last `bnez`, and every `idle` line by the record it
follows. The addresses: `c_a` (beq) 0x80000074, `n_a` (bnez) 0x80000078, `c_b` 0x800000a4,
`n_b` 0x800000a8, `c_c` 0x800000d0, `n_c` 0x800000d4.

```
FNR == NR { if ($2 ~ /^<(loop|n)_[abc]>:$/) a[substr($2, 2, length($2) - 3)] = $1; next }
{
  if ($1 == "idle") { cyc += $2; if (pl != "") c["loop " pl ", after " ppc ": idle " $2]++; next }
  cyc++; pc = substr($1, 4); pl = ""
  n = split("a b c", ls, " ")
  for (i = 1; i <= n; i++) if (pc >= a["loop_" ls[i]] && pc <= a["n_" ls[i]]) pl = ls[i]
  if (pl != "") { r[pl]++; if (pc == a["loop_" pl] && !(pl in s)) s[pl] = cyc; if (pc == a["n_" pl]) e[pl] = cyc; ppc = pc }
}
END {
  for (i = 1; i <= n; i++) print "loop " ls[i] ": records " r[ls[i]] ", cycles " e[ls[i]] - s[ls[i]] + 1
  for (k in c) print k ", " c[k] " times"
}
```

## Measured

```
=== Stall
cycles=3169 instret=1971
loop a, after 80000078: idle 2, 99 times
loop a: records 600, cycles 798
loop b, after 800000a4: idle 2, 100 times
loop b, after 800000a8: idle 2, 99 times
loop b: records 600, cycles 998
loop c, after 800000cc: idle 1, 100 times
loop c, after 800000d4: idle 2, 99 times
loop c: records 500, cycles 798
=== Forward
cycles=2970 instret=1971
loop a, after 80000078: idle 2, 99 times
loop a: records 600, cycles 798
loop b, after 800000a4: idle 2, 100 times
loop b, after 800000a8: idle 2, 99 times
loop b: records 600, cycles 998
loop c, after 800000d4: idle 2, 99 times
loop c: records 500, cycles 698
=== EarlyBranch
cycles=2515 instret=1971
loop a, after 80000078: idle 1, 99 times
loop a: records 600, cycles 699
loop b, after 800000a4: idle 1, 100 times
loop b, after 800000a8: idle 1, 99 times
loop b: records 600, cycles 799
loop c, after 800000d4: idle 1, 99 times
loop c: records 500, cycles 599
```

## Prediction and measurement

| loop | Stall pred / meas | Forward pred / meas | EarlyBranch pred / meas |
|---|---|---|---|
| A (not taken) | 798 / 798 | 798 / 798 | 699 / 699 |
| B (taken) | 998 / 998 | 998 / 998 | 799 / 799 |
| C (one nop) | 798 / 798 | 698 / 698 | 599 / 599 |

Every number matches, and so does every `idle` line:

- No `idle` comes before the `beq` of loops A and B on any variant: the sequence never stalls.
- The taken `beq` of loop B (after 0x800000a4) costs 2, 2, 1 every time, even though its target
  is the next instruction.
- The `bnez` costs 2, 2, 1 in 99 of 100 iterations (the last one is not taken).
- Only loop C on Stall has an `idle 1` before its `beq` (after the nop at 0x800000cc).

There is no difference to explain.

## Waveform (Stall)

`make -C 4-pipeline sim VARIANT=Stall ELF=... SIM_ARGS="+trace=$PWD/build/q2-Stall.fst"`, opened in
GTKWave. One cycle is 2 ps, and cycle 0 starts at 3748 ps. The signals: `fetch.io_deq_bits_pc`
(the instruction in ID), `fetch.io_deq_ready` (ID takes it this cycle), `fetch.io_deq_valid`, and
`hazard.io_stall`.

Loop A, second iteration (3876 to 3894 ps):

![Loop A on Stall: the beq at 0x80000074 is in ID for one cycle and io_stall stays 0](figures/t4-q2-a.png)

- 3882 ps (cycle 67): `80000074`, the `beq`, is in ID for one cycle and leaves at once. `io_stall` is 0 the
  whole time. The `add` is in WB by then and writes the register file before ID reads it.
- 3884 ps: `78` (`bnez`). 3886 ps: `7C` with `io_deq_ready` 0: the `bnez` redirects from EX and
  this wrong-path word is dropped. 3888 ps: `io_deq_valid` 0, the fetch unit has nothing yet (the
  `74` shown is an old value of the queue). 3890 ps: `64`, the loop start. These two cycles are the
  `idle 2` after the `bnez`.

Loop C, second iteration (7490 to 7510 ps), to compare:

![Loop C on Stall: the beq at 0x800000d0 is in ID for two cycles, with io_stall 1 in the first](figures/t4-q2-c.png)

- 7496 ps (cycle 1874): `800000D0`, the `beq`, is in ID with `io_stall` 1 and `io_deq_ready` 0. The `add` is in
  MEM, and Stall has no forwarding, so the branch waits.
- 7498 ps: the `add` is in WB, `io_stall` drops and the `beq` leaves. That one cycle is the
  `idle 1` before the `beq`.

With one more nop (loop A) the same `add` is one stage further on when the branch reaches ID, and
the stall cycle is gone.
