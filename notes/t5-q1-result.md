# T5 Q1 result (qrcode-table-M, VARIANT=Stall; other variant: Forward)

Prediction: `notes/t5-q1.md`, commit 970cf40, pushed before this run.

```
make bench-one VARIANT=Stall ARCH=rv32im_zicsr BENCH_OUT=../build/t5-q1-stall.csv
make bench-one VARIANT=Forward ARCH=rv32im_zicsr BENCH_OUT=../build/t5-q1-forward.csv
```

```
task,variant,arch,benchmark,cycles,instret,cpi,score,score_unit,run_cycles,run_instret,run_cpi,exit,hpm_cycles,hpm_instret,hpm1,hpm2,hpm3,hpm4,hpm5,hpm6,hpm7,hpm8
T5,Stall,rv32im_zicsr,qrcode-table-M,1505529,637716,2.361,-,-,7683531,3217229,2.388,0,1505553,637732,92548,83770,0,390250,167540,83770,133679,34
T5,Forward,rv32im_zicsr,qrcode-table-M,1158504,637716,1.817,-,-,5920339,3217141,1.840,0,1158528,637732,92548,83770,0,43225,167540,83770,133679,34
```

## Prediction and measurement

| | Stall predicted | Stall measured | Forward predicted | Forward measured |
|---|---|---|---|---|
| hpm1 | 92548 | 92548 | 92548 | 92548 |
| hpm2 | 83770 | 83770 | 83770 | 83770 |
| hpm4 | 390250 | 390250 | 43225 | 43225 |
| hpm5 | 167540 | 167540 | 167540 | 167540 |
| hpm6 | 83770 | 83770 | 83770 | 83770 |
| hpm7 | 133679 | 133679 | 133679 | 133679 |
| hpm8 | 34 | 34 | 34 | 34 |
| hpm_instret | 637732 | 637732 | 637732 | 637732 |
| hpm_cycles | 1505553 | 1505553 | 1158528 | 1158528 |
| cycles (csv) | about 1505531 | 1505529 | about 1158506 | 1158504 |
| CPI | 2.361 | 2.361 | 1.817 | 1.817 |

Every event and hpm_cycles is exact on both variants. The only difference is the `cycles` column,
2 lower than my "about" on both. I got that number by adding the hpm difference to T4's `cycles`,
but the `cycles` region (between the SimCtrl markers) is not the hpm region: on T4 it is 22 cycles
shorter, on T5 24. So 2 of the extra bus cycles fall between the hpm start or stop and the
markers. I did not look at which ones.

## The CPI change, event by event

Stall, from 2.026 to 2.361, +0.335 per instruction (instret 637716):

- D-side wait: +133679 / 637716 = +0.210 (one per load or store)
- I-side wait: +83770 / 637716 = +0.131 (one per taken branch or jump)
- load-use: -4070 / 637716 = -0.006 (bubbles hidden behind a data wait)

Forward, from 1.476 to 1.817, +0.341: the same two waits, and hpm4 unchanged.

The bus costs Forward a little more than Stall in cycles per instruction, because Stall gets
back the 4070 load-use bubbles that a data wait hides, and Forward has none of those to hide.
