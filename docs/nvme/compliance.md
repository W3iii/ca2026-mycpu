# Compliance

This file lists every place where `subset.md` departs from the three
specifications of `pins.md`. Each departure names the rule it breaks, what
the controller does instead, and why.

The departures have three causes, and the file is grouped by them:

1. **The platform.** The T5 SoC has no PCI Express and one interrupt line.
2. **The simulation.** There is no wall clock, only cycles.
3. **Scope.** Commands and features the workloads never use are left out.

## 1. The platform

| Specification | Requires | This controller | Why |
|---|---|---|---|
| PCIe 3.8.1 to 3.8.5 | PCI configuration space, power management, MSI, MSI-X and PCI Express capabilities | None. The properties sit at the fixed address `NVME_BASE` behind `MemPortSlave`. | The SoC has no PCI bus; the core reaches peripherals through memory-mapped ports. |
| Base Fig. 328 | VID and SSVID carry the PCI vendor and subsystem vendor IDs; IEEE carries the vendor's OUI | All three are 0 (`identify.md`). | There is no PCI function and no registered vendor. |
| PCIe 3.5.1.1, Fig. 9 | Pin-based interrupts use one vector; several vectors need multiple MSI messages | Five vectors (0 to 4) share the one `meip` line. VS_IVEC tells the handler which are pending. | The core has one external interrupt input. Several vectors are still needed: configuration D compares four CQs on four vectors with four CQs on one. |
| PCIe 3.5.1.1, Fig. 9 | A vector's status bit is set only while its INTM bit is clear | `IS[v]` ignores `INTM[v]`; the mask gates only `io.irq`. Unmasking a pending vector raises `io.irq` at once. | The status then depends only on the queues. A driver that masks a vector while it drains a CQ cannot lose a completion that arrives meanwhile. |

## 2. The simulation

| Specification | Requires | This controller | Why |
|---|---|---|---|
| Base 5.2.26.2.2, Fig. 474 | Interrupt Coalescing TIME is in 100 µs units | TIME is in units of VS_COAL_UNIT cycles (default 1,024). | A simulation has cycles, not microseconds. In cycles, TIME can be compared directly with VS_TR and the measured latencies. |

## 3. Scope

| Specification | Requires | This controller | Why |
|---|---|---|---|
| Base Fig. 28 | Get Log Page, Abort and Asynchronous Event Request are mandatory; Delete I/O SQ and Delete I/O CQ are mandatory over PCIe | All five get Invalid Command Opcode. | No workload needs them. Queues live until CC.EN is cleared, and errors are reported in the completion status. |
| Base Fig. 326, Base 3.5.1 | CNS 03h (Namespace Identification Descriptor list) is mandatory; initialization step 8 identifies the command sets and namespaces | Identify supports CNS 00h, 01h and 02h; CNS 03h gets Invalid Field in Command. The driver's step 8 is CNS 02h, then CNS 00h. | There is one namespace and it has no EUI-64, NGUID or UUID to describe. |
| Base, Asynchronous Event Request | An invalid doorbell write is reported to the host as an error event | It is ignored and counted in VS_BADDB. | Asynchronous Event Request is not implemented (above). The counter keeps the event visible to tests. |
| Base Figs. 45 and 46 | Bits 11:00 of ASQ and ACQ are reserved | They are stored, and a nonzero value sets CSTS.CFS at enable. | Directed test 1 must be able to present a misaligned admin queue; a reserved field that always read 0 could not be refused. |
| Base Fig. 44 | ASQS and ACQS allow up to 4,096 entries | At most 16 entries; a larger admin queue sets CSTS.CFS at enable. | Every queue uses the same 16-entry state as the I/O queues (CAP.MQES = 15). |

## Optional features left out

These are optional, so leaving them out is not a departure; they are listed
so that nothing is assumed: SGLs, metadata and protection information, fused
operations, namespaces other than 1, a volatile write cache, the controller
memory buffer, the persistent memory region, boot partitions, NVM subsystem
reset and shutdown, weighted round robin arbitration, saved and default
feature values, and every optional admin command.
