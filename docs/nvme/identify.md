# Identify Data

The three structures that Identify returns (`subset.md` section 6.4). Each is
4,096 bytes and constant for a given build. **Every byte not listed here is
0.** Multi-byte fields are little endian. Directed test 2 compares each
structure with this file byte for byte.

Values are chosen by one rule: report what the controller really does, and
report 0 for anything it does not model (power, temperature, PCI identity).

## 1. Identify Controller, CNS 01h (Base Fig. 328)

### Fields that are not 0

| Bytes | Field | Value | Why |
|---|---|---|---|
| 23:04 | SN | `"MYCPU-NVME-0001"` | fixed serial number |
| 63:24 | MN | `"MyCPU NVMe Controller"` | fixed model number |
| 71:64 | FR | `"1.0"` | fixed firmware revision |
| 77 | MDTS | `02h` | 2^2 pages of 4 KiB = 16 KiB, the 4-LBA limit |
| 83:80 | VER | `0002_0300h` | 2.3.0, same as the VS property |
| 111 | CNTRLTYPE | `01h` | I/O controller |
| 260 | FRMW | `03h` | one firmware slot, read only |
| 512 | SQES | `66h` | I/O SQ entries are 64 bytes, minimum and maximum |
| 513 | CQES | `44h` | I/O CQ entries are 16 bytes, minimum and maximum |
| 519:516 | NN | `0000_0001h` | one namespace |
| 525 | VWC | `06h` | no volatile write cache; Flush accepts NSID `FFFFFFFFh` |
| 1023:768 | SUBNQN | `"nqn.2026-12.io.github.w3iii:mycpu-nvme"` | subsystem name, null terminated |

SN, MN and FR are ASCII, left justified and padded with spaces (`20h`)
(Base 1.4.2). SUBNQN is UTF-8 and ends with a `00h` byte (Base 4.7).

### Mandatory fields that are 0

| Bytes | Field | Meaning of 0 here |
|---|---|---|
| 01:00, 03:02 | VID, SSVID | no PCI vendor (`compliance.md`, platform) |
| 72 | RAB | one command per arbitration turn |
| 75:73 | IEEE | no OUI |
| 79:78 | CNTLID | controller 0 |
| 87:84, 91:88 | RTD3R, RTD3E | power transitions not reported |
| 95:92 | OAES | no asynchronous events |
| 99:96 | CTRATT | no optional attributes |
| 257:256 | OACS | no optional admin commands |
| 258, 259 | ACL, AERL | 0's based limits; Abort and Asynchronous Event Request are not implemented |
| 261, 262 | LPA, ELPE | no log pages |
| 263 | NPSS | one power state (0's based) |
| 264 | AVSCC | no vendor-specific command format |
| 267:266, 269:268 | WCTEMP, CCTEMP | temperature not reported |
| 515:514 | MAXCMD | not reported |
| 521:520 | ONCS | no optional NVM commands, no saved or selected features |
| 523:522, 524 | FUSES, FNA | no fused operations, no Format NVM |
| 527:526, 529:528 | AWUN, AWUPF | one LBA is atomic (0's based) |
| 530, 531 | ICSVSCC, NWPC | no vendor-specific I/O format, no write protection |
| 2079:2048 | PSD0 | power state 0 with nothing reported |

### Bytes, in hex

| Offset | Bytes |
|---|---|
| 4 to 23 (SN) | `4D 59 43 50 55 2D 4E 56 4D 45 2D 30 30 30 31 20 20 20 20 20` |
| 24 to 63 (MN) | `4D 79 43 50 55 20 4E 56 4D 65 20 43 6F 6E 74 72 6F 6C 6C 65 72` then 19 × `20` |
| 64 to 71 (FR) | `31 2E 30 20 20 20 20 20` |
| 77 | `02` |
| 80 to 83 | `00 03 02 00` |
| 111 | `01` |
| 260 | `03` |
| 512, 513 | `66 44` |
| 516 to 519 | `01 00 00 00` |
| 525 | `06` |
| 768 to 805 (SUBNQN) | `6E 71 6E 2E 32 30 32 36 2D 31 32 2E 69 6F 2E 67 69 74 68 75 62 2E 77 33 69 69 69 3A 6D 79 63 70 75 2D 6E 76 6D 65` |
| 806 | `00` (terminator; already 0) |

## 2. Identify Namespace, CNS 00h, NSID 1 (NVM 4.1.5.1, Figs. 114 and 116)

With `N = NVME_MEDIA_BYTES / 4,096` (default 1 MiB, so `N = 256`):

| Bytes | Field | Value | Why |
|---|---|---|---|
| 07:00 | NSZE | `N` | every LBA of the media |
| 15:08 | NCAP | `N` | all of it can be allocated |
| 23:16 | NUSE | `N` | no thin provisioning |
| 131:128 | LBAF0 | LBADS = 12 (bits 23:16) | 4,096-byte LBAs, no metadata (MS = 0), best performance (RP = 0) |

Every other field is 0, including the mandatory NSFEAT, NLBAF (0's based:
one LBA format), FLBAS (format 0, no metadata), MC, DPC and DPS (no
protection information).

| Offset | Bytes at the default size |
|---|---|
| 0 to 7 | `00 01 00 00 00 00 00 00` |
| 8 to 15 | `00 01 00 00 00 00 00 00` |
| 16 to 23 | `00 01 00 00 00 00 00 00` |
| 130 | `0C` |

## 3. Active Namespace ID list, CNS 02h (Base 5.2.13.2.2)

The list holds the active NSIDs greater than the command's NSID, as 32-bit
entries, then zeros.

| Command NSID | Bytes 0 to 3 | Rest |
|---|---|---|
| 0 | `01 00 00 00` | 0 |
| 1 to `FFFFFFFDh` | 0 | 0 |
| `FFFFFFFEh`, `FFFFFFFFh` | refused with Invalid Namespace or Format | |
