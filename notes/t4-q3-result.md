# T4 Q3 result (COUNTER mhpmcounter7)

Prediction: `notes/t4-q3.md`, commit 4d32293 (the program is b56f0dc), pushed before these runs.

```
E=build/sw/mycpu/rv32im_zicsr
make -C 4-pipeline sim VARIANT=<v> ELF=$PWD/$E/csrloop.elf SIM_ARGS="+retire-log=$PWD/build/q3-<v>.retire"
awk -f build/q3.awk build/q3-<v>.retire | sort
```

Addresses: `loop` (addi) 0x80000074, `read` (csrr) 0x80000078, `use` (add) 0x8000007c, `back`
(bnez) 0x80000080. `build/q3.awk` counts the loop's records, the cycles from its first `addi` to
its last `bnez`, every `idle` line by the record it follows, and the differences between
consecutive values the `csrr` reads (its `val=`):

```
function hex(h,   i, r) { r = 0; for (i = 1; i <= length(h); i++) r = r * 16 + index("0123456789abcdef", substr(h, i, 1)) - 1; return r }
$1 == "idle" { cyc += $2; if (pp != "") c["after " pp ": idle " $2]++; next }
{
  cyc++; pc = substr($1, 4); pp = ""
  if (pc >= "80000074" && pc <= "80000080") {
    pp = pc; n++
    if (pc == "80000074" && !s) s = cyc
    if (pc == "80000080") e = cyc
    if (pc == "80000078") for (i = 1; i <= NF; i++) if ($i ~ /^val=/) {
      v = hex(substr($i, 5)); if (k++) d[v - prev]++; else first = v; prev = v
    }
  }
}
END {
  print "records " n ", cycles " e - s + 1 ", CPI " (e - s + 1) / n
  print "first read " first ", last read " prev
  for (x in d) print "reads differ by " x ": " d[x] " times"
  for (x in c) print x ", " c[x] " times"
}
```

## Measured

```
=== Stall
cycles=1447 instret=607
after 80000074: idle 2, 100 times
after 80000078: idle 2, 100 times
after 80000080: idle 2, 99 times
first read 6, last read 402
reads differ by 4: 99 times
records 400, cycles 998, CPI 2.495
=== Forward
cycles=1369 instret=607
after 80000074: idle 2, 100 times
after 80000078: idle 2, 100 times
after 80000080: idle 2, 99 times
first read 6, last read 402
reads differ by 4: 99 times
records 400, cycles 998, CPI 2.495
=== EarlyBranch
cycles=1226 instret=607
after 80000074: idle 2, 100 times
after 80000078: idle 2, 100 times
after 80000080: idle 1, 99 times
first read 6, last read 402
reads differ by 4: 99 times
records 400, cycles 899, CPI 2.2475
```

The first `csrr` records on Stall:

```
pc=80000078 inst=b07025f3 next=8000007c rd=11 val=00000006 mem=- csr=- trap=- halt=0 mip=-
pc=80000078 inst=b07025f3 next=8000007c rd=11 val=0000000a mem=- csr=- trap=- halt=0 mip=-
pc=80000078 inst=b07025f3 next=8000007c rd=11 val=0000000e mem=- csr=- trap=- halt=0 mip=-
```

## Prediction and measurement

| | Stall pred / meas | Forward pred / meas | EarlyBranch pred / meas |
|---|---|---|---|
| idle after `addi` | 2 / 2 | 2 / 2 | 2 / 2 |
| idle after `csrr` | 2 / 2 | 2 / 2 | 2 / 2 |
| idle after `add` | none / none | none / none | none / none |
| idle after `bnez` (99 times) | 2 / 2 | 2 / 2 | 1 / 1 |
| loop cycles | 998 / 998 | 998 / 998 | 899 / 899 |
| CPI over the loop | 2.495 / 2.495 | 2.495 / 2.495 | 2.248 / 2.2475 |
| reads one iteration apart differ by | 4 / 4 | 4 / 4 | 4 / 4 |

Everything matches. In steady state an iteration takes 10 cycles on Stall and Forward (CPI 2.5)
and 9 on EarlyBranch (CPI 2.25). The csrr part is the same on all three, and only the flush of
the loop branch differs.

## The "other" cycles of each csrr

The counter counts event 8 ("other"). Two reads one iteration apart differ by exactly 4 on every
variant, so each iteration has 4 "other" cycles, and nothing else in the loop makes any. The two
`idle 2` lines show where they are:

- `idle 2` after the `addi`: the `csrr` waits in ID while the `addi` goes through EX and MEM.
- `idle 2` after the `csrr`: the `add` waits in ID while the `csrr` is in EX and MEM.

The flush cycles after the `bnez` are event 5 and are not in the difference of 4.

The first value is 6, not 4. The two `csrw` before the loop serialize too. `csrw mcountinhibit`
waits 2 cycles behind `csrw mhpmcounter7`, the `li t0` after it waits 2 more, and the first
`csrr` waits 2 for the `addi`. Then the values go 6, 10, 14, ... up to 6 + 99 x 4 = 402.

## What the add waits for

The `add` reads `a1` right after the `csrr`. The only cycles it loses are the `idle 2` between the
`csrr` and the `add`. That is the `add` waiting for the `csrr` to leave MEM (`behind_serial`),
not for its value. Every younger instruction waits that long, and
the counter counts these 2 cycles as "other", not as load-use stall (event 4). When the `add`
leaves ID the `csrr` is in WB, so the value comes from the register file and the hazard unit has
nothing left to stall for.
