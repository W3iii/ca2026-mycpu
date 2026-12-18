# T5 Q3 result (a store to a VGA palette entry against a store to RAM)

Prediction: `notes/t5-q3.md`, pushed before this run. Forward, rv32im_zicsr, no wait states.

```
make sim ARCH=rv32im_zicsr ELF=.../devstore.elf SIM_ARGS="+retire-log=/tmp/t5-dev.retire"
```

```
devstore: 100 device and 100 RAM stores
cycles=2453 instret=988
```

## Cycles per iteration

From the retire log, the distance between two `sw` records of the same loop:

```
palette sw apart 8 99
ram sw apart 7 99
```

All 99 distances are 8 in the palette loop and 7 in the RAM loop, as predicted. One iteration
of each, from the middle of the loop:

```
pc=80000078 ... addi                                    pc=80000098 ... addi
idle 2                                                  idle 1
pc=8000007c ... mem=w:20000040:4:00336699               pc=8000009c ... mem=w:80001d00:4:00336699
pc=80000080 ... bnez                                    pc=800000a0 ... bnez
idle 3                                                  idle 3
```

The store waits 2 cycles in MEM for the palette and 1 for RAM, and the taken branch costs 3
(flush 2, fetch wait 1) in both. So a device store costs one cycle more than a RAM store.

| | predicted | measured |
|---|---|---|
| RAM loop, cycles per iteration | 7 | 7 |
| palette loop, cycles per iteration | 8 | 8 |
| data waits per RAM store | 1 | 1 (idle 1) |
| data waits per palette store | 2 | 2 (idle 2) |

## One device store, cycle by cycle

`MAX_CYCLES=476 SIM_ARGS="+trace=... +trace-start=462"`, the 50th palette store (it retires in
cycle 469). The data master (`d_master`) and the VGA's port (`vga`). A cycle is 2 ps, and cycle
462 starts at 4654 ps.

![The 50th palette store: AW and W in cycle 467, the VGA's request and answer in 468, B in 469](figures/t5-q3-wave.png)

| cycle | time | AWVALID | AWREADY | WVALID | WREADY | BVALID | VGA req.valid | VGA resp.valid |
|---|---|---|---|---|---|---|---|---|
| 467 | 4664 ps | 1 | 1 | 1 | 1 | 0 | 0 | 0 |
| 468 | 4666 ps | 0 | 0 | 0 | 0 | 0 | 1 | 1 |
| 469 | 4668 ps | 0 | 0 | 0 | 0 | 1 | 0 | 0 |

`io_axi_aw_bits_addr` is `20000040` the whole time. BREADY is not in the trace: the master drives
it with the constant `true.B`, and firtool removed the wire. The VGA's `req.ready` is missing for
the same reason. Both are 1 in every cycle.

- 467: AW and W both transfer, into the `MemPortSlave`'s one-entry buffers.
- 468: the shell shows the request to the VGA from its buffers. The VGA takes it and answers in the
  same cycle. Nothing happens on the AXI side.
- 469: B is valid from the shell's response register, and with BREADY 1 it transfers. The store
  leaves MEM and retires in this cycle.

This matches the prediction except for AWREADY and WREADY in cycle 469: I predicted 1 there
(the shell's buffers are empty again), and they are 0. The READY that the data master sees is
not the shell's own. It comes through the crossbar's arbiter for the VGA (5.2): when the data
master does not ask (`io.high.aw.valid` 0), the arbiter gives the channel to the instruction
master, so `io.high.aw.ready` is 0. In 468 it is 0 also because the decoder still has the write
outstanding (`aw_open` is 0 until the B transfer). The next store's AW and W, 8 cycles later at
4680 ps, get READY 1 in their own cycle, as in 467.

## Why a device store costs one cycle more

- The crossbar adds no cycle. Decoder and arbiter are combinational, and the arbiter gives the
  VGA to the data master in the cycle it asks (467).
- The `MemPortSlave` adds one. Every AXI output of it comes from a register: AW and W go into
  buffers, so the VGA sees the request one cycle after the transfer (468), and B comes from a
  register, so it is valid one cycle after the VGA's answer (469). Two cycles from AW to B.
- The RAM's write channel performs the write in the cycle of AW and W and has B valid in the next
  cycle. One cycle from AW to B.
