# T5 Q2 result (RAM_WAIT=1, qrcode-table-H, Forward)

Prediction: `notes/t5-q2.md`, pushed before this run.

```
make bench-one RAM_WAIT=1 ARCH=rv32im_zicsr BENCH_OUT=../build/t5-q2.csv
```

```
task,variant,arch,benchmark,cycles,instret,cpi,score,score_unit,run_cycles,run_instret,run_cpi,exit,hpm_cycles,hpm_instret,hpm1,hpm2,hpm3,hpm4,hpm5,hpm6,hpm7,hpm8
T5,Forward+w1,rv32im_zicsr,qrcode-table-H,2822184,1023198,2.758,-,-,8874511,3217185,2.758,0,2822211,1023214,176936,134044,0,68949,268088,863283,421710,31
```

## Prediction and measurement

| | RAM_WAIT=0 | predicted | measured | difference |
|---|---|---|---|---|
| hpm1 | 176936 | 176936 | 176936 | 0 |
| hpm2 | 134044 | 134044 | 134044 | 0 |
| hpm4 | 68949 | (sum below) | 68949 | |
| hpm5 | 268088 | 268088 | 268088 | 0 |
| hpm6 | 134044 | (sum below) | 863283 | |
| hpm4 + hpm6 | 202993 | 986167 | 932232 | -53935 |
| hpm7 | 210855 | 421710 | 421710 | 0 |
| hpm8 | 34 | 34 | 31 | -3 |
| hpm_cycles | 1882120 | 2876149 | 2822211 | -53938 |
| cycles (csv) | 1882096 | about 2876125 | 2822184 | -53941 |
| CPI | 1.839 | 2.811 | 2.758 | -0.053 |

The data side is exact: 2 waits per load or store. The divider, the taken branches and the
flushes do not change. hpm4 does not change either, so no load-use cycle turned into a fetch wait.
The whole miss is in hpm6, the fetch waits: 53935 fewer than my model, 1.9 % of the cycles. The
measured CPI is below my model (2.811), and so also below the no-overlap bound (3.046): the fetch
hides in other waits even more than I assumed.

hpm8 is 3 lower. I did not look into it.

## The CPI change, event by event

From 1.839 to 2.758, +0.919 per instruction (instret 1023198):

- fetch waits (hpm6): +729239 / 1023198 = +0.713
- data waits (hpm7): +210855 / 1023198 = +0.206
- other (hpm8): -3, nothing

So one wait state costs about 0.71 cycles per instruction on the fetch side and 0.21 on the data
side. Every fetch pays it, but only one instruction in five is a load or store.

## Why the fetch waits are lower than the model

My model says an instruction that came 1 cycle after the one before now comes 2 cycles after it,
because the fetch takes 2 cycles. That is only true when the fetch queue is empty. While the core
waits for something else, the fetch unit keeps fetching and fills the queue. After the wait the
next instructions are already there and come one per cycle.

The retire log of this run shows it right after the load in the waveform below:

```
cycle 5960132 pc=800000f8 inst=00412603 val=00000003    lw a2, 4(sp)
idle 2
cycle 5960135 pc=800000fc inst=01012503 val=80002f5c
cycle 5960136 pc=80000100 inst=00040593 val=00000029
cycle 5960137 pc=80000104 inst=000a0713 val=8000328c
cycle 5960138 pc=80000108 inst=fff00693 val=ffffffff
```

Four instructions in four cycles, although a fetch takes 2 cycles each.

To check this I added a queue to the model with awk: the fetch makes half a word per cycle while
the queue has room for C words, each instruction takes one word, and a redirect empties it.

```
C 1 queue model cycles 2876149   (the same as my prediction)
C 2 queue model cycles 2750600
C 3 queue model cycles 2741399
C 4 queue model cycles 2735118
```

The measurement, 2822211, is between C = 1 and C = 2. So the queue saves cycles, but less than an
ideal queue of 2 words would. The real fetch gets a whole word every 2 cycles, not half a word
every cycle, and at a taken branch the master may still be busy with a fetch of the wrong path.
The retire log cannot separate these two effects, so I leave the 53935 cycles as "the queue helps
less than an ideal one".

## One fetch and one load in a waveform

`make sim VARIANT=Forward RAM_WAIT=1 ... MAX_CYCLES=5960150 SIM_ARGS="+trace=... +trace-start=5960118"`,
the instruction master (`io_i_*`) and the data master (`io_d_*`) at the crossbar. A clock cycle is
2 ps.

![RAM_WAIT=1: fetches of 0x800000f8 onward on the I side, and the loads at 0x803fff74 and 0x803fff80 on the D side](figures/t5-q2-wave.png)

- Fetch: `io_i_ar_valid` and `io_i_r_valid` are high in the same cycles, every second cycle. A
  fetch has its AR in cycle t and its R in t + 2, and the next AR goes out in that same cycle
  t + 2 (the master takes a new request in the cycle of the response). One wait cycle between, so
  a word every 2 cycles: `800000F8`, `800000FC`, `80000100`, ... and their words `00412603`,
  `01012503`, `00040593`, ... on `io_i_r_bits_data`.
- Load: `lw a2, 4(sp)` reads `803FFF74`. `io_d_ar_valid` is high for one cycle, the next cycle has
  neither AR nor R (the wait state), and `io_d_r_valid` comes in the cycle after that with
  `00000003`, the value in the retire log. The next load, `lw a0, 16(sp)` at `803FFF80`, gets
  `80002F5C` the same way.
- During the load's wait the I side keeps going: there are AR and R pulses on `io_i_*` in the
  cycles where the D side waits. This is the queue filling up, and why four instructions retire
  in a row after the load.
