# Directed Tests

Each test checks rules of `subset.md` with fixed inputs and exact expected
values. Together with the randomized `NvmeStressSpec` and the twelve
mutants, they answer whether the controller implements the subset as
written.

Every test runs twice: in a ChiselSim spec under
`5-soc/src/test/scala/mycpu/soc/nvme/` against a Scala host, and in the
`nvme-directed` program on the core, which prints `PASS` or `FAIL` per test
and is compared with its `expected.txt`.

A status is written `SCT/SC`, for example `1/01` for Invalid Queue
Identifier. Every error status also has DNR = 1, and every success is `0/00`
with DNR = 0.

## Overview

| # | Test | Rules (`subset.md`) | Spec | Mutants it must catch |
|---|---|---|---|---|
| 1 | Reset, enable and fatal status | §2, §3.3 | NvmeAdminSpec | |
| 2 | Identify | §6.4, `identify.md` | NvmeAdminSpec | |
| 3 | Number of Queues | §6.5 | NvmeAdminSpec | |
| 4 | Queue creation errors | §6.6 | NvmeAdminSpec | |
| 5 | Phase tag and SQHD over three wraps | §6.1, §7.4 | NvmeIoSpec | phase-stuck, sqhd-stale |
| 6 | Full SQ and invalid doorbells | §3.7, §7.4 | NvmeIoSpec | |
| 7 | CQ space holds back only its own SQ | §7.4 | NvmeIoSpec | cq-overrun |
| 8 | PRP layouts | §7.3 | NvmeIoSpec | prp-flat, prp-nochain |
| 9 | Dies and out-of-order completion | §7.2 | NvmeIoSpec | cid-prev, die-serial |
| 10 | Command errors | §6.3, §7.1 | NvmeIoSpec | |
| 11 | Flush | §7.1 | NvmeIoSpec | |
| 12 | Round robin over five SQs | §7.4 | NvmeIoSpec | rr-fixed |
| 13 | Interrupts and coalescing | §8 | NvmeIrqSpec | coal-admin, coal-stale, is-early-clear |
| 14 | Programmed I/O | §5 | NvmeIoSpec | |
| 15 | Disable with commands in flight | §3.3 | NvmeIoSpec | |
| 16 | Interrupt before `wfi` | §8.1 | NvmeIrqSpec | |

The mutants `sqhd-stale`, `cid-prev` and `cqe-dw3-first` are also caught by
the stress test.

## 1. Reset, enable and fatal status

**Reset values.** Every property and vendor register reads its reset value
from `subset.md` §2 and §4, among them CAP `0x0101_000F` / `0x0800_0020`,
VS `0x0002_0300`, CRTO `0x0000_0001`, VS_ID `0x4E56_4D31`, VS_DIES 4, VS_TR
8,192, VS_TPROG 16,384 and VS_COAL_UNIT 1,024. Writing all ones to CAP, VS,
CSTS, CRTO and VS_ID changes nothing.

**Enable and disable.** With a valid admin queue, CSTS.RDY follows CC.EN
within 16 cycles in both directions.

| Case | Expected |
|---|---|
| AQA with ASQS = 16 (17 entries) | CFS = 1, RDY = 0 |
| ASQ = RAM base + `800h` (misaligned) | CFS = 1, RDY = 0 |
| ACQ outside the RAM | CFS = 1, RDY = 0 |
| each of the above, then CC.EN = 0 and a valid enable | CFS = 0, RDY = 1 |

## 2. Identify

| Case | Expected |
|---|---|
| CNS 01h | 4,096 bytes equal to `identify.md` §1 |
| CNS 00h, NSID 1 | equal to `identify.md` §2 |
| CNS 02h, NSID 0 | equal to `identify.md` §3: `01 00 00 00`, then zeros |
| CNS 03h | `0/02` |

## 3. Number of Queues

Run in this order, since a request after a queue exists fails before its
fields are checked.

| Case | Expected |
|---|---|
| Set NSQR = NCQR = `FFFFh` (65,535) | `0/02` |
| Set NSQR = NCQR = 7 (8 and 8) | `0/00`, DW0 = `0003_0003h` |
| Get | DW0 = `0003_0003h` |
| Set again after creating one I/O CQ | `0/0C` |

## 4. Queue creation errors

Number of Queues grants 4 and 4, and CC.IOSQES = 6, CC.IOCQES = 4, unless
the case says otherwise. Each case starts from a fresh enable.

| Case | Expected |
|---|---|
| Create CQ before Number of Queues | `1/01` |
| CQ with QID 0 | `1/01` |
| CQ with QID 5 | `1/01` |
| CQ with QSIZE 0 | `1/02` |
| CQ with QSIZE 16 | `1/02` |
| CQ with IEN = 1 and IV 0 | `1/08` |
| CQ with IEN = 1 and IV 5 | `1/08` |
| CQ with PC = 0 | `0/02` |
| CQ with its base outside the RAM | `0/02` |
| CQ with QID 1 twice | first `0/00`, second `1/01` |
| SQ 1 before CQ 1 exists | `1/00` |
| SQ with CQID 0 | `1/00` |
| SQ with CC.IOSQES = 0 | `1/02` |

## 5. Phase tag and SQHD over three wraps

One pair of 16 entries; the CQ memory is zeroed before creation. The host
submits 15 commands with one tail doorbell write, then refills one per
completion, for 48 commands in all.

Expected:

* the phase tag is 1 for the first 16 entries of the CQ, 0 for the next 16,
  1 for the last 16;
* each SQHD equals the SQ head when that completion job started;
* at least one completion has an SQHD greater than its own slot index + 1,
  so `sqhd-stale` gives a different value.

## 6. Full SQ and invalid doorbells

With VS_CTRL bit 0 set, the host puts 15 commands in a 16-entry SQ.

| Case | Expected |
|---|---|
| the driver tries a 16th command | refused by the driver, no doorbell written |
| SQ tail doorbell 16, then 17 | ignored, VS_BADDB +2 |
| CQ head doorbell past the CQ tail | ignored, VS_BADDB +1 |
| doorbell of SQ 4, not created | ignored, VS_BADDB +1 |
| VS_CTRL bit 0 cleared | all 15 commands complete with `0/00` |

## 7. CQ space holds back only its own SQ

Pair 1 has a 4-entry CQ and a 16-entry SQ with 8 commands; pair 2 keeps
completing commands meanwhile. Sentinel words sit just beyond the head of
CQ 1. The host acknowledges after each fill until all 8 are done.

Expected: at most 3 commands of SQ 1 in flight at any time; VS_CQHOLD
greater than 0; pair 2's completions continue; sentinels never overwritten;
phase tags correct after each fill.

## 8. PRP layouts

Each page carries its own data pattern, checked word by word.

| Case | Expected |
|---|---|
| 4 KiB at PRP1 offset `800h`, PRP2 a page | `0/00`, data correct |
| 16 KiB at offset 0, a list of 3 | `0/00`, data correct |
| 16 KiB at PRP1 offset `200h`, list pointer at offset `FF0h`, chaining after one data entry | `0/00`, data correct |
| 16 KiB at PRP1 offset `200h`, list pointer at offset `FE0h`; 4 entries end the page and the last is data | `0/00`, data correct |
| list pointer at offset `FF4h` | `0/13` |
| a list entry with a nonzero offset | `0/13` |
| a data page outside the RAM | `0/04`, no data job in the log |

## 9. Dies and out-of-order completion

VS_DIES = 2 and VS_TR = 8,192, more than twice X4K at RAM_WAIT 0 and 1, so
Read B's die step ends after Read C's data job whatever order the DMA picks.
With fetches held, Read A (LBA 0), Read B (LBA 2) and Read C (LBA 1) go into
one SQ in that order, then the hold is released.

Expected: C completes before B; each CID matches its data; the log shows B
starting on die 0 only after A ends there.

## 10. Command errors

| Case | Expected |
|---|---|
| admin opcode `FFh` | `0/01` |
| I/O opcode `FFh` | `0/01` |
| Read with NSID 2 | `0/0B` |
| Read of the last LBA with NLB = 1 | `0/80` |
| Read with NLB = 4 (5 LBAs) | `0/02` |
| Read with FUSE = 1 | `0/02` |
| Read with PSDT = 1 | `0/02` |

## 11. Flush

| Case | Expected |
|---|---|
| Flush, NSID 1 | `0/00` |
| Flush, NSID `FFFFFFFFh` | `0/00` |

## 12. Round robin over five SQs

With fetches held, the admin SQ and the four I/O SQs each get 3 commands.

Expected after the release: the fetch order in the log visits all five SQs
once per round, in the same rotation, for three rounds.

## 13. Interrupts and coalescing

THR and TIME are set explicitly in every case.

| Case | Expected |
|---|---|
| THR = 3, TIME = 255 | IS rises at the 4th entry |
| THR = 255, TIME = 2 | IS rises 2 × VS_COAL_UNIT cycles after the first entry, within 2 cycles |
| CD = 1 on the vector | IS rises at the 1st entry |
| an admin completion, coalescing configured | IS[0] rises at once |
| an error completion | IS rises at once |
| 2 entries posted, 1 acknowledged | IS stays set |
| entries posted during the handler all acknowledged | the next interrupt needs THR + 1 new entries |
| an entry on a masked vector | no `io.irq`; writing INTMC raises it at once |

## 14. Programmed I/O

| Case | Expected |
|---|---|
| Write an LBA through a queue, read it with PIO | the 1,024 words match |
| PIO_CMD with CC.EN = 1 | error bit set, nothing else changes |
| PIO_DATA access with the port closed | error bit set, a load returns 0 |

## 15. Disable with commands in flight

With 8 commands in flight, the host clears CC.EN and then only polls CSTS,
so the core makes no RAM access.

Expected: no AXI transaction is abandoned; the bus checkers stay silent; no
completion job starts after the write to CC; RDY falls within
`1,024 × (1 + RAM_WAIT) + 64 + 16` cycles of that write.

## 16. Interrupt before `wfi`

A completion arrives after the driver's last check of the CQ and before its
`wfi`.

Expected: in NvmeIrqSpec, `io.irq` stays high until the entry is
acknowledged; in `nvme-directed`, the core wakes and the test finishes.
