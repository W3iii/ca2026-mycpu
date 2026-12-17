# T2 Q3 result (div s11, s11, a7 = 34 / 1, cycles 8614 to 8648)

Measured after the prediction (notes/t2-q3.md) was pushed.

    make -C 2-rv32im sim ELF=.../build/q1/sw/mycpu/rv32im/qrcode.elf MAX_CYCLES=8700 \
        SIM_ARGS="+trace=.../build/q3/q3.fst +trace-start=8610"

The run stops at cycle 8700 (timeout, as intended). In the FST one cycle is 2 ps, and cycle 8610
starts at 25481 ps, so cycle N starts at 25481 + 2 * (N - 8610). Three screenshots in GTKWave:
25481-25501, 25517-25531 and 25551-25565 ps.

## What the waveform shows

| cycle | ps | pc | wen | state | count | quotient | req.valid | req.ready | busy | resp.valid | done/completes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 8613 | 25487 | 80000DA0 | 1 | Idle | 00 | 00000022 | 0 | 1 | 0 | 0 | 1 |
| 8614 | 25489 | 80000DA4 | 0 | Idle | 00 | 00000022 | 1 | 1 | 0 | 0 | 0 |
| 8615 | 25491 | 80000DA4 | 0 | Setup | 00 | 00000022 | 1 | 0 | 1 | 0 | 0 |
| 8616 | 25493 | 80000DA4 | 0 | Iterate | 00 | 00000022 | 1 | 0 | 1 | 0 | 0 |
| 8617 | 25495 | 80000DA4 | 0 | Iterate | 01 | 00000044 | 1 | 0 | 1 | 0 | 0 |
| 8618 | 25497 | 80000DA4 | 0 | Iterate | 02 | 00000088 | 1 | 0 | 1 | 0 | 0 |
| 8628-8633 | 25517- | 80000DA4 | 0 | Iterate | 0C-11 | 00022000 ... 00440000 | 1 | 0 | 1 | 0 | 0 |
| 8645 | 25551 | 80000DA4 | 0 | Iterate | 1D | 40000004 | 1 | 0 | 1 | 0 | 0 |
| 8646 | 25553 | 80000DA4 | 0 | Iterate | 1E | 80000008 | 1 | 0 | 1 | 0 | 0 |
| 8647 | 25555 | 80000DA4 | 0 | Iterate | 1F | 00000011 | 1 | 0 | 1 | 0 | 0 |
| 8648 | 25557 | 80000DA4 | 1 | Finish | 00 | 00000022 | 1 | 0 | 1 | 1 | 1 |
| 8649 | 25559 | 80000DA8 | 0 | Idle | 00 | 00000022 | 0 | 1 | 0 | 0 | 1 |

remainder is 0 and divisor is 1 in every cycle shown.

- The request is accepted in 8614 (req.valid and req.ready both 1, state Idle).
- The response is in 8648 (state Finish, resp.valid 1), 34 cycles later.
- The PC stays at 80000DA4 from 8614 to 8648, and wen is 0 from 8614 to 8647. It is 1 only in
  8648, when s11 gets 34. done and completes are 0 for exactly the same cycles.
- After setup: quotient 0x22, remainder 0. After iteration 1: 0x44, 0. After iteration 2: 0x88,
  0. That is exactly what I worked out by hand: shifted = {0, quotient[31]} = 0 < 1, so nothing is
  subtracted and a 0 is shifted in.
- The end is worth looking at too. The two 1 bits of 34 (bits 5 and 1) leave the top of quotient
  in iterations 27 and 31. Each time shifted = 1 >= 1, so a 1 goes in at the bottom: 0x40000004
  (top part 010 still to come, quotient bits so far 100 = 34 >> 3), 0x80000008, 0x00000011, and
  finally 0x22 = 34.

## Prediction vs. result

Everything in the table matches notes/t2-q3.md: the two cycles (8614, 8648), the PC, the write
enable, and quotient/remainder after setup and the first two iterations. I had not predicted the
values near the end (0x40000004 and so on); those I checked afterwards.
