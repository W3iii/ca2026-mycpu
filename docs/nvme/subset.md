# The Written Subset

This is the contract of the storage controller `NvmeCtrl` on the T5 SoC.
The RTL, the driver and the tests are all written against it.

It follows the order in which a driver meets the controller: the registers
it programs after reset (sections 1 to 5), the queues and admin commands that
set up I/O (section 6), the I/O path (section 7), and the interrupts
(section 8). Each rule cites the part of the specification it implements or
says "vendor specific". Departures are in `compliance.md`.

| Short name | Specification (see `pins.md`) |
|---|---|
| Base | NVM Express Base Specification 2.3 |
| NVM | NVM Express NVM Command Set Specification 1.2 |
| PCIe | NVMe over PCIe Transport Specification 1.1 |

## 1. Access conventions

* The block sits at `NVME_BASE = 0x1000_4000`, size `0x2000`, and exists only
  with `NVME=1`. Offsets below are relative to it.
* It is reached through `MemPortSlave`: a response comes at least two cycles
  after the request, and at most one access is taken every two cycles
  (`MemPortSlave.scala` lines 28 to 32).
* A write takes effect only with `wstrb = 0xF`; a partial write is ignored,
  as in SimCtrl and the CLINT (vendor specific).
* A 64-bit property is two 32-bit words, the low word first (Base 3.1.4).
* Reserved fields, and offsets not listed here, read 0 and ignore writes.

Access types: RO read only, RW read and write, RW1S write 1 to set, RW1C
write 1 to clear, WO write only (reads 0).

## 2. Property map

| Offset | Name | Access | Reset | Source |
|---|---|---|---|---|
| `00h` | CAP (64 bits) | RO | `0x0800_0020_0101_000F` | Base Fig. 36 |
| `08h` | VS | RO | `0x0002_0300` (2.3.0) | Base 3.1.4 |
| `0Ch` | INTMS | RW1S | 0 | Base Fig. 39 |
| `10h` | INTMC | RW1C | 0 | Base Fig. 40 |
| `14h` | CC | RW | 0 | Base Fig. 41 |
| `1Ch` | CSTS | RO | 0 | Base Fig. 42 |
| `24h` | AQA | RW | 0 | Base Fig. 44 |
| `28h` | ASQ (64 bits) | RW | 0 | Base Fig. 45 |
| `30h` | ACQ (64 bits) | RW | 0 | Base Fig. 46 |
| `68h` | CRTO | RO | `0x0000_0001` | Base Fig. 57 |
| `1000h`–`1024h` | doorbells | WO | | PCIe 3.1.2 |
| `1800h`–`1828h` | vendor block | section 4 | | Base Fig. 34 |
| `1900h`–`190Ch` | programmed I/O | section 5 | | vendor specific |

NSSR (`20h`) is not implemented, since CAP.NSSRS = 0.

## 3. Properties

### 3.1 CAP (Base Fig. 36)

| Bits | Field | Value | Meaning |
|---|---|---|---|
| 60:59 | CRMS | `01b` | CRWMS = 1, required since Base 2.0 |
| 55:52 | MPSMAX | 0 | 4 KiB pages only |
| 51:48 | MPSMIN | 0 | 4 KiB pages only |
| 44:37 | CSS | `01h` | NVM command set only |
| 35:32 | DSTRD | 0 | doorbells 4 bytes apart |
| 31:24 | TO | 1 | 500 ms |
| 18:17 | AMS | 0 | round robin only |
| 16 | CQR | 1 | queues are physically contiguous |
| 15:00 | MQES | 15 | 16 entries per queue (0's based) |

Every other field is 0: no subsystem reset or shutdown, no CMB, PMR or boot
partitions. Low word `0x0101_000F`, high word `0x0800_0020`.

### 3.2 CC and CSTS (Base Figs. 41 and 42)

| CC bits | Field | Use |
|---|---|---|
| 23:20 | IOCQES | must be 4 (16-byte entries) before an I/O CQ is created |
| 19:16 | IOSQES | must be 6 (64-byte entries) before an I/O SQ is created |
| 15:14 | SHN | shutdown, section 3.3 |
| 13:11, 10:07, 06:04 | AMS, MPS, CSS | stored, no effect: only one choice is supported |
| 00 | EN | enable, section 3.3 |

CRIME (bit 24) is RO 0, since CAP.CRIMS = 0.

| CSTS bits | Field | Behavior |
|---|---|---|
| 03:02 | SHST | `01b` while a shutdown waits for commands in flight, `10b` when none are left, `00b` after CC.EN falls |
| 01 | CFS | set when CC.EN rises with an invalid admin queue; cleared with CC.EN |
| 00 | RDY | follows CC.EN, section 3.3 |

ST, PP and NSSRO stay 0.

### 3.3 Enable, disable and shutdown (Base 3.5.1)

**CC.EN 0 → 1.** The controller checks the admin queue: ASQS and ACQS at
most 15, ASQ and ACQ page aligned (bits 11:00 zero), and each queue wholly
inside the RAM, high words included. If all pass, RDY rises within 16
cycles; otherwise CFS is set and RDY stays 0 until CC.EN is cleared.

**CC.EN 1 → 0.** No new DMA job starts, and the one in progress finishes.
Then all queues and slots are dropped, die timers stop, coalescing state
clears, and RDY falls within 16 cycles of the DMA going idle. The DMA is idle
within `1,024 × (1 + RAM_WAIT) + 64` cycles of the write to CC, if the core
makes no RAM access meanwhile. A dropped write may leave its LBAs partly
written.

**CC.SHN ≠ 0.** Fetching stops, commands in flight complete, and SHST goes to
`10b` once none are left.

### 3.4 Admin queue properties (Base Figs. 44 to 46)

AQA holds ASQS (bits 11:00) and ACQS (bits 27:16), 0's based. ASQ and ACQ
hold the base addresses, bits 63:12 by the specification. All 64 bits are
stored, bits 11:00 included, so that a misaligned base can be refused at
enable (section 3.3, `compliance.md`).

### 3.5 INTMS and INTMC (Base Figs. 39 and 40)

Bits 04:00 hold one mask bit `INTM[v]` per vector `v` = 0 to 4. Writing 1 to
INTMS sets the bit, writing 1 to INTMC clears it, and either reads back
`INTM[4:0]`. The mask gates only `io.irq`, not `IS[v]` (section 8,
`compliance.md`).

### 3.6 CRTO (Base Fig. 57)

CRWMT = 1 (500 ms), CRIMT = 0.

### 3.7 Doorbells (PCIe 3.1.2.1 and 3.1.2.2)

With DSTRD = 0, SQ `y` tail is at `1000h + 8y` and CQ `y` head at
`1000h + 8y + 4`, for `y` = 0 (admin) to 4. Bits 15:00 carry the new tail or
head.

A doorbell write is ignored and counted in VS_BADDB when the value is at
least the queue's size, when a head would pass the CQ's tail, or when the
queue does not exist.

## 4. Vendor-specific block (Base Fig. 34)

| Offset | Name | Access | Reset | Meaning |
|---|---|---|---|---|
| `1800h` | VS_ID | RO | `0x4E56_4D31` | "NVM1" |
| `1804h` | VS_DIES | RW, CC.EN = 0 | 4 | 1, 2 or 4 |
| `1808h` | VS_TR | RW, CC.EN = 0 | 8,192 | read time per LBA, cycles |
| `180Ch` | VS_TPROG | RW, CC.EN = 0 | 16,384 | program time per LBA, cycles |
| `1810h` | VS_COAL_UNIT | RW, CC.EN = 0 | 1,024 | cycles per coalescing TIME unit |
| `1814h` | VS_IVEC | RO | 0 | bit `v` = `IS[v] & ~INTM[v]` |
| `1818h` | VS_DONE | RO | 0 | completion entries posted |
| `181Ch` | VS_IRQS | RO | 0 | rising edges of `io.irq` |
| `1820h` | VS_BADDB | RO | 0 | ignored doorbell writes |
| `1824h` | VS_CQHOLD | RO | 0 | cycles an SQ with commands waited for CQ space |
| `1828h` | VS_CTRL | RW | 0 | bit 0 holds all fetches (test aid) |

"RW, CC.EN = 0" registers ignore writes while CC.EN = 1, and timing registers
accept 1 to 2^20 only. Counters are 32 bits, wrap, and clear only on reset.

## 5. Programmed I/O (vendor specific)

The baseline path of configuration A. It works only while CC.EN = 0 and
RDY = 0.

| Offset | Name | Access | Meaning |
|---|---|---|---|
| `1900h` | PIO_LBA | RW | LBA of the transfer |
| `1904h` | PIO_CMD | WO | 1 read, 2 write |
| `1908h` | PIO_STATUS | RO | bit 0 busy, bit 1 port open, bit 2 error |
| `190Ch` | PIO_DATA | RW | the LBA's 1,024 words, in order |

Writing PIO_CMD clears the error bit and starts a transfer. A **read** is
busy for VS_TR on die `PIO_LBA mod VS_DIES`, then opens the port for 1,024
loads. A **write** opens the port for 1,024 stores, then is busy for
VS_TPROG.

The error bit is set, and nothing else changes, for: another PIO_CMD value;
PIO_CMD while CC.EN = 1, busy or the port is open; an LBA beyond the media;
a PIO_DATA access while the port is closed (a load returns 0).

## 6. Queue entries and admin commands

### 6.1 Entries (Base 4.1 and 4.2, Figs. 91, 92, 97, 98, 100)

A submission entry is 64 bytes:

| Dword | Fields | Use |
|---|---|---|
| 0 | OPC 07:00, FUSE 09:08, PSDT 15:14, CID 31:16 | FUSE and PSDT must be 0 |
| 1 | NSID | checked per command |
| 2–5 | CDW2, CDW3, MPTR | ignored |
| 6–9 | PRP1, PRP2 | data pointers or queue base (section 7.3) |
| 10–15 | CDW10–CDW15 | command specific |

A completion entry is 16 bytes:

| Dword | Fields |
|---|---|
| 0 | command-specific result, else 0 |
| 1 | 0 |
| 2 | SQHD 15:00 (the SQ head when the completion job starts), SQID 31:16 |
| 3 | CID 15:00, P 16, SC 24:17, SCT 27:25, CRD 29:28 = 0, M 30 = 0, DNR 31 |

DNR is 1 for every error. The entry is written dword 0 to 3, so the phase tag
lands last, and it counts as posted at the B transfer of dword 3 (Base 4.2.4).

### 6.2 Status codes (Base Figs. 101, 102, 505, 510)

| SCT | SC | Name |
|---|---|---|
| 0h | 00h | Successful Completion |
| 0h | 01h | Invalid Command Opcode |
| 0h | 02h | Invalid Field in Command |
| 0h | 04h | Data Transfer Error |
| 0h | 0Bh | Invalid Namespace or Format |
| 0h | 0Ch | Command Sequence Error |
| 0h | 13h | PRP Offset Invalid |
| 0h | 80h | LBA Out of Range (also NVM Fig. 17) |
| 1h | 00h | Completion Queue Invalid |
| 1h | 01h | Invalid Queue Identifier |
| 1h | 02h | Invalid Queue Size |
| 1h | 08h | Invalid Interrupt Vector |
| 1h | 0Dh | Feature Identifier Not Saveable (value to confirm in Base 2.3) |

### 6.3 How a command is checked

Checks run in the order listed for each command, and the first one that
fails decides the status. Two checks come first for every admin command:

1. opcode not supported → Invalid Command Opcode
2. FUSE or PSDT nonzero → Invalid Field in Command

The admin NSID is ignored, except by Identify CNS 00h and 02h.

| Opcode | Command | Section |
|---|---|---|
| `06h` | Identify | 6.4 |
| `09h`, `0Ah` | Set Features, Get Features | 6.5 |
| `05h` | Create I/O Completion Queue | 6.6 |
| `01h` | Create I/O Submission Queue | 6.6 |

### 6.4 Identify (Base 5.2.13, Figs. 323 and 326)

CNS is CDW10 bits 07:00; CNTID and CDW11 are ignored. The 4 KiB result goes
to PRP1 and PRP2 under the PRP rules of section 7.3. DW0 is 0.

| CNS | Returns |
|---|---|
| 00h | Identify Namespace of namespace 1 (`identify.md`) |
| 01h | Identify Controller, Base Fig. 328 (`identify.md`) |
| 02h | active namespace list: `1` then zeros if NSID is 0; all zeros otherwise |

Checks: 3. CNS not 00h, 01h or 02h → Invalid Field in Command; 4. CNS 00h
with NSID ≠ 1, or CNS 02h with NSID `FFFFFFFEh` or `FFFFFFFFh` → Invalid
Namespace or Format; 5. PRP offset → PRP Offset Invalid; 6. outside the RAM
→ Data Transfer Error.

### 6.5 Set Features and Get Features (Base 5.2.26, Figs. 401 and 196)

FID is CDW10 bits 07:00; SV is bit 31 (Set), SEL bits 10:08 (Get). Only the
current value (SEL = 000b) exists, and nothing can be saved.

Checks: 3. FID not 07h, 08h or 09h → Invalid Field in Command; 4. Set with
SV = 1 → Feature Identifier Not Saveable; 5. Get with SEL ≠ 000b → Invalid
Field in Command; 6. the feature's own checks.

| FID | Feature | CDW11 | Behavior |
|---|---|---|---|
| 07h | Number of Queues (5.2.26.2.1, Figs. 472, 473) | NSQR 15:00, NCQR 31:16, 0's based | grants `min(NSQR, 3)`, `min(NCQR, 3)` in DW0; 8 and 8 gives `0003_0003h` |
| 08h | Interrupt Coalescing (5.2.26.2.2, Fig. 474) | THR 07:00 (0's based), TIME 15:08 | stored and returned by Get; 0 in either disables coalescing; I/O CQs only |
| 09h | Interrupt Vector Configuration (5.2.26.2.3, Fig. 475) | IV 15:00, CD 16 | stores CD for vector IV; Get returns IV and CD |

Feature checks: Number of Queues after an I/O queue was created since CC.EN
rose → Command Sequence Error; NSQR or NCQR `FFFFh` → Invalid Field in
Command; Interrupt Vector Configuration with IV 0 or above 4 → Invalid Field
in Command. Get Number of Queues returns the granted values, or 0 before any Set. All
values reset to 0.

### 6.6 Create I/O CQ and SQ (Base 5.3, Figs. 502 to 510)

Both take the queue base in PRP1, QID in CDW10 bits 15:00, QSIZE (0's based)
in bits 31:16, and PC in CDW11 bit 0. A CQ adds IEN (bit 1) and IV (bits
31:16). An SQ adds CQID (bits 31:16); QPRIO and NVMSETID are ignored.

| Order | Condition | Status |
|---|---|---|
| 3 | Number of Queues not set since CC.EN rose | Invalid Queue Identifier |
| 4 | QID 0, above the granted count, or already in use | Invalid Queue Identifier |
| 5 | CC.IOCQES ≠ 4 (CQ) or CC.IOSQES ≠ 6 (SQ) | Invalid Queue Size |
| 6 | QSIZE 0 or above MQES | Invalid Queue Size |
| 7 | PC = 0 | Invalid Field in Command |
| 8 | base not page aligned, or the queue not wholly in the RAM | Invalid Field in Command |
| 9 | CQ: IEN = 1 and IV not 1 to 4 | Invalid Interrupt Vector |
| 9 | SQ: CQID 0 or no such I/O CQ | Completion Queue Invalid |

A new CQ starts with head and tail 0 and phase 1; the host has cleared its
phase tags (Base 4.2.4). A new SQ joins the round robin after the existing
queues.

## 7. I/O path

### 7.1 Commands and checks

| Opcode | Command | Source |
|---|---|---|
| `02h` | Read | NVM 3.3.4 |
| `01h` | Write | NVM 3.3.6 |
| `00h` | Flush | Base 7.2 |

Read and Write take SLBA in CDW10–11 and NLB (0's based) in CDW12 bits 15:00.
The rest of CDW12–15 is ignored: no cache, metadata or protection
information. An LBA is 4,096 bytes.

| Order | Condition | Status |
|---|---|---|
| 1 | opcode not above | Invalid Command Opcode |
| 2 | FUSE or PSDT nonzero, or NLB above 3 | Invalid Field in Command |
| 3 | NSID ≠ 1 | Invalid Namespace or Format |
| 4 | SLBA + NLB + 1 above NSZE | LBA Out of Range |
| 5 | a PRP offset rule broken (7.3) | PRP Offset Invalid |
| 6 | a PRP, list page or data page outside the RAM | Data Transfer Error |

The whole PRP list is read and checked before the first data beat, so a
refused command moves no data and sends no address outside the RAM.

Flush accepts NSID 1 or `FFFFFFFFh` (else Invalid Namespace or Format),
uses no die, and succeeds at once: without a volatile cache it has no effect.

### 7.2 Media and dies (vendor specific)

The media holds `NVME_MEDIA_BYTES / 4,096` LBAs (NSZE = NCAP = NUSE); an LBA
never written has unspecified contents. A command goes to die
`SLBA mod VS_DIES`, and each die serves its commands in fetch order:

* **Read**: die busy `VS_TR × (NLB + 1)` cycles, then data media → RAM.
* **Write**: data RAM → media, then die busy `VS_TPROG × (NLB + 1)` cycles.

A command completes after its last step. Completion order is not guaranteed,
even for overlapping LBAs (Base 3.4.1).

### 7.3 PRP rules (Base 4.3, Figs. 109 to 112)

A transfer of `L = (NLB + 1) × 4 KiB` from PRP1 offset `off1` touches
`n = ceil((off1 + L) / 4 KiB)` pages, 1 to 5.

| `n` | PRP2 is |
|---|---|
| 1 | reserved, ignored |
| 2 | the second data page, offset 0 |
| 3–5 | a PRP list pointer, qword aligned, any offset |

PRP1 may have any dword-aligned offset. Data entries in a list have offset 0.
If the list runs past the end of its page, the page's last entry points to
the next list page and is qword aligned. At most 4 data entries and one chain
pointer are read (10 words).

Breaking any of these alignment or offset rules gives PRP Offset Invalid. An
address any of whose bytes fall outside `0x8000_0000` to
`0x8000_0000 + RAM_BYTES - 1` gives Data Transfer Error. Every address is
checked before it is sent, because the RAM decodes only its low address bits
(`Axi4LiteRam.scala` lines 12 to 15).

### 7.4 Fetching and completion (Base 3.3.1.2.1, 3.3.1.5, 3.4.4.1, 4.2.4)

Fetching is round robin over the admin SQ and the I/O SQs, one command per
turn. An SQ takes its turn only if a slot is free (`NVME_SLOTS`, default 16),
VS_CTRL bit 0 and CC.SHN are 0, and its CQ has room for every command of its
SQs in flight plus this one. Each cycle an SQ with commands waits for CQ room
adds 1 to VS_CQHOLD. A full CQ thus stops only its own SQs.

A queue is full when head = tail + 1 (mod size), so 16 entries hold 15
commands.

A completion entry goes to the CQ's tail with the current phase: 1 on the
first pass, inverted on each wrap. The tail advances when the entry is
posted.

### 7.5 DMA (vendor specific)

The DMA is one `Axi4LiteIO` master on the low side of an `Axi4LiteArbiter`
in front of the RAM's data port; the core's data master keeps the high side.
It keeps one read and one write outstanding, issues the next request in the
cycle of the previous response, offers AW with W, and holds RREADY and
BREADY high. The media gives one word per cycle.

Jobs run whole, never interrupted, highest priority first:

| Priority | Job | Words |
|---|---|---|
| 1 | post a completion entry | 4 |
| 2 | fetch a command | 16 |
| 3 | read a PRP list | ≤ 10 |
| 4 | move one data page | ≤ 1,024 |

Slots bound the fetches and commands in flight bound the completions, so
data jobs are never starved. **X4K**, a lone 4 KiB read's data phase from
its first data AW to its last data B, both included, is at most
`1,024 × (1 + RAM_WAIT) + 4` cycles.

## 8. Interrupts and coalescing

### 8.1 Vectors (PCIe 3.5.1.1, vendor specific)

Vector 0 is the admin CQ's. An I/O CQ with IEN = 1 names a vector 1 to 4,
and CQs may share one; IEN = 0 raises nothing. `IS[v]` is the raw status of
vector `v`, independent of `INTM[v]`. `io.irq` is the OR of
`IS[v] & ~INTM[v]` and joins `meip` with SimCtrl, the UART and the phone.
Unmasking a pending vector raises `io.irq` at once.

### 8.2 The rule (Base 5.2.26.2.2 and 5.2.26.2.3, PCIe 3.5)

Per vector, `u[v]` counts unacknowledged entries in its CQs, `a[v]` the
entries posted since `IS[v]` last rose or `u[v]` was last 0, and `t[v]` the
cycles since the first of those. An entry is posted at the B transfer of its
dword 3.

1. `IS[v]` falls when a CQ head doorbell brings `u[v]` to 0; `a[v]` and
   `t[v]` restart.
2. `IS[v]` rises at once on a post for vector 0, for a vector with CD = 1,
   when THR or TIME is 0, and for any error completion.
3. Otherwise `IS[v]` rises when `a[v] ≥ THR + 1` or
   `t[v] ≥ TIME × VS_COAL_UNIT`, and `a[v]` and `t[v]` restart.
4. A head doorbell that leaves `u[v]` above 0 changes nothing.
5. When a doorbell and a post hit `v` in the same cycle, the acknowledgment
   is applied first (rule 1 or 4), then the post is counted and rules 2 and
   3 are evaluated.

TIME counts VS_COAL_UNIT cycles, not 100 µs (`compliance.md`).
