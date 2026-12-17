# T2 Q1 result (QR_TEXT "MYCPU P76144281 175")

Measured after the prediction (notes/t2-q1.md) was pushed.

## Runs

    make -C software qrcode ARCH=rv32im QR_TEXT='MYCPU P76144281 175' BUILD=../build/q1
    make -C 2-rv32im sim ELF=.../build/q1/sw/mycpu/rv32im/qrcode.elf SIM_ARGS="+retire-log=.../q1-34.retire"
    make -C 2-rv32im sim DIV_LATENCY=66 ELF=... SIM_ARGS="+retire-log=.../q1-66.retire"

| level | version | cycles (34) | cycles (66) | instret (both) |
|---|---|---|---|---|
| L | 2 | 510772 | 565556 | 452555 |
| M | 2 | 514520 | 569304 | 456303 |
| Q | 2 | 521111 | 575735 | 463064 |
| H | 3 | 708307 | 789715 | 621802 |
| whole run | | 2321494 | 2570166 | 2057280 |

## Cost of one special case

muldiv divides by zero and INT_MIN by -1 on purpose. Its retire logs have 42 `idle 1` and
2486 `idle 34` lines on the 34-cycle model, and 42 `idle 1` and 2486 `idle 66` lines on the
66-cycle model. So a special case costs 1 cycle on both, and a normal division costs L.

## From the four numbers

    c34 - i34 = 2321494 - 2057280 = 264214
    c66 - i66 = 2570166 - 2057280 = 512886
    d = (512886 - 264214) / 32 = 248672 / 32 = 7771
    s = 264214 - 34 * 7771 = 0

Check: 66 * 7771 = 512886. The retire logs agree: 7771 `idle 34` lines and 7771 `idle 66` lines,
no `idle 1`.

## instret

The same on both models, 2057280. The only thing in the output that depends on the latency is the
cycle counts, and all of them have 6 digits on both models (510772 to 789715). So printf does the
same work and executes the same number of divisions.

## Prediction vs. result

| | predicted | measured |
|---|---|---|
| versions | 2, 2, 2, 3 | 2, 2, 2, 3 |
| instret equal | yes | yes |
| s | 0 | 0 |
| d | about 8000 | 7771 |
| c34 - i34 | about 272000 | 264214 |
| c66 - i66 | about 528000 | 512886 |

d was 2.9 % too high. Per level, (cycles - instret - 9) / 34 is 1712, 1712, 1707 and 2544
divisions, and 96 are outside the timed regions. The three version 2 levels were close to my 1720,
and the 100 outside was close too. The miss is almost all in H: I expected about 2720 for
version 3 (4.8 per data module), but it was 2544 (4.5 per module). The 4.8 came from the default
text's version 3 to 5 symbols, and it does not hold exactly for every symbol.
