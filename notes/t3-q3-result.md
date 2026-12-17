# T3 Q3 result (hpmgcd)

Measured after the prediction (notes/t3-q3.md) was pushed.

    make -C 3-csr-trap sim ELF=.../hpmgcd.elf SIM_ARGS="+retire-log=.../q3-hpmgcd.retire"

    perf: A mcycle 2323
    perf: A minstret 385
    perf: A event 1 1938
    perf: A event 2 58
    perf: A event 3 0
    ...
    perf: A event 8 0
    perf: A mcycle - minstret = 1938, events 1+4+5+6+7+8 = 1938
    gcd sum: 116
    partition: mcycle - minstret equals the sum of events 1, 4, 5, 6, 7, 8
    perf: B mcycle 2321
    perf: B minstret 385
    perf: B event 1 1938
    perf: B event 2 58
    perf: B event 3 0
    ...
    perf: B event 8 0
    perf: B mcycle - minstret = 1936, events 1+4+5+6+7+8 = 1938
    cycles=26054 instret=18302

## Prediction vs. result

| | predicted A | measured A | predicted B | measured B |
|---|---|---|---|---|
| mcycle | 2323 | 2323 | 2321 | 2321 |
| minstret | 385 | 385 | 385 | 385 |
| event 1 | 1938 | 1938 | 1938 | 1938 |
| event 2 | 58 | 58 | 58 | 58 |
| events 3-8 | 0 | 0 | 0 | 0 |

All exact. The gcd sum is 116, as in bash.

## The end of A and B in the retire log

    499:   pc=800002b8 inst=32079073 ... csr=320:000007fd   A: csrw mcountinhibit (freeze)
    500:   pc=800002bc inst=b00025f3 ... val=00000913       A: csrr mcycle = 2323
    10615: pc=80000310 inst=b00025f3 ... val=00000911       B: csrr mcycle = 2321, before the freeze

In A the freeze comes first, so the read sees the final value. In B the read comes two counted
cycles before the end (its own cycle and the freezing `csrw`), so it sees 2321. The counter
itself still ends at 2323, and `minstret`, read after the freeze, counted the `csrr` too.

## What each counter does with the moved instruction

The moved instruction is the `csrr mcycle`. In B it runs while the counters still count:

- `mcycle`: counts its cycle (and the freezing `csrw` after it), but the value the program keeps
  is the one read in that cycle, from before both: 2 less than the final count.
- `minstret`: counts it as a retired instruction. B has no `mv` (it does not keep the sum), so
  the total is 385 in both runs.
- event 1 (divider busy): nothing, it is not a division.
- event 2 (taken branch or jump): nothing, it is not a branch.
- events 3 to 8: nothing. It retires in one cycle, so it is no cycle without a retired
  instruction.

So `mcycle - minstret` is 1936 against 1938 for the events. Nothing is miscounted: the identity
only holds if all counters are read from the same frozen moment.
