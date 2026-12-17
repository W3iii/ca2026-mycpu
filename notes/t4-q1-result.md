# T4 Q1 result (I_WAIT=1, D_WAIT=3, VARIANT=Stall)

Prediction: `notes/t4-q1.md`, commit 154db99, pushed before this run.

```
make -C 4-pipeline bench-one I_WAIT=1 D_WAIT=3 VARIANT=Stall BENCH_OUT=../build/q1.csv
```

```
task,variant,arch,benchmark,cycles,instret,cpi,score,score_unit,run_cycles,run_instret,run_cpi,exit,hpm_cycles,hpm_instret,hpm1,hpm2,hpm3,hpm4,hpm5,hpm6,hpm7,hpm8
T4,Stall+i1+d3,rv32im_zicsr,dhrystone,781051,243020,3.214,364,DMIPS/MHz*1000,869295,273369,3.180,0,781105,243041,0,43509,0,118000,87018,43509,289509,28
```

## Prediction and measurement

| | default | predicted | measured | difference |
|---|---|---|---|---|
| hpm1 | 0 | 0 | 0 | 0 |
| hpm2 | 43509 | 43509 | 43509 | 0 |
| hpm4 | 119500 | 119500 | 118000 | -1500 |
| hpm5 | 87018 | 87018 | 87018 | 0 |
| hpm6 | 0 | 43509 | 43509 | 0 |
| hpm7 | 0 | 289509 | 289509 | 0 |
| hpm8 | 28 | 28 | 28 | 0 |
| hpm_instret | 243041 | 243041 | 243041 | 0 |
| hpm_cycles | 449587 | 782605 | 781105 | -1500 |
| cycles (`t4.csv`) | 449539 | about 782557 | 781051 | -1506 |
| CPI | 1.850 | 3.220 | 3.214 | -0.006 |

hpm6 and hpm7 are exact. The only miss is hpm4, 1500 load-use stall cycles fewer than predicted.
The `cycles` column misses by 6 more than hpm_cycles because my "about" for it just reused the
hpm difference; the program's region is a little different from the hpm region.

## The CPI change, event by event

From 1.850 to 3.214, +1.364 (per instruction, instret 243020):

- D-side wait: +289509 / 243020 = +1.191
- I-side wait: +43509 / 243020 = +0.179
- load-use stall: -1500 / 243020 = -0.006

## Why hpm4 went down by 1500

I wrote that while MEM waits, "EX and ID do not move, so no bubble is made". That is true when EX
holds an instruction. But when EX holds a bubble, `ex_free` is 1 (`!ex.valid`), so EX takes
whatever ID gives it even while MEM waits.

Take three instructions `A` (writes r), `S` (a load or store), `C` (reads r). On Stall, `C` waits 1
cycle in ID for `A` to reach WB, and that bubble goes into EX right behind `S`. With wait states
`S` sits in MEM for 3 more cycles. During that time `A` finishes, `C` stops stalling and moves into
EX over the bubble. The bubble never reaches MEM, so it is never counted. Its cycle is hidden in
the D-side wait, which is still counted in full (3 per access).

To check it, I counted in the default run's retire log (same hpm region) every access record that
is followed right away by `idle 1`. This is a stall caused by an older instruction, not by the
access itself (a load used by the next instruction gives `idle 2` on Stall):

```
r then idle 1 1000
r then idle 2 11500
w then idle 1 500
```

1000 + 500 = 1500, exactly the difference: 3 per Dhrystone loop (500 loops). The first ones:

```
pc=8000068c inst=00e42623 ... mem=w:800051ac:4:00000005 ...   sw   a4, 12(s0)
idle 1
pc=80000468 inst=81c1a583 ... mem=r:800027f4:4:00000005 ...   lw   a1, -2020(gp)
idle 1
pc=80000754 inst=01812403 ... mem=r:803fff48:4:00000000 ...   lw   s0, 24(sp)
idle 1
```

The `r then idle 2` stalls (11500) are not hidden: there the consumer needs the load in MEM
itself, so it keeps stalling until the load is answered. 11500 is also Forward's hpm4: the same
load-use pairs, 1 cycle each there.

## Fetch depth

hpm6 is exactly 43509 = 1 x hpm2, so there is no I-side wait on straight-line code. Only the one
extra cycle after each redirect is left. This matches the derivation: `I_WAIT=1` needs a depth of
w + 2 = 3, and `fetchDepth` is 4. With depth 4 the largest I_WAIT that still gives one
instruction per cycle is 2.
