// SPDX-License-Identifier: MIT
// T3 Q3: the counters around a function of my own, measured as perf does.
// gcd_sum adds up the greatest common divisors of 16 pairs with Euclid's
// algorithm: a loop, and a division (remu) by a divisor that changes. Event n
// is counted by mhpmcounter<n + 2>; all counters are frozen with mcountinhibit,
// zeroed, released for the call and frozen again.
//
// The measurement runs twice. In A the counters are frozen, then mcycle is
// read. In B the final csrw mcountinhibit comes one instruction later:
// mcycle is read first, while the counters still count, then they are frozen.
//
// The counts are printed on perf: lines; the other lines hold on every core
// from T3 on. Class privileged: mcountinhibit, MyCPU with Zicsr only.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))

#define INHIBIT_ALL 0x7fdu  // CY, IR, HPM3..HPM10

// The end of a measurement, as two instructions in one asm statement.
#define FREEZE_THEN_READ "csrw mcountinhibit, %1\n\tcsrr %0, mcycle"
#define READ_THEN_FREEZE "csrr %0, mcycle\n\tcsrw mcountinhibit, %1"

// volatile, so that the compiler cannot work the sums out in advance
static volatile uint32_t base = 1000;

// The measured function: Euclid's algorithm on 16 pairs.
__attribute__((noipa)) static uint32_t gcd_sum(uint32_t n)
{
    uint32_t s = 0;

    for (uint32_t i = 1; i <= n; i++) {
        uint32_t a = base + 37 * i, b = 12 * i;
        while (b != 0) {
            uint32_t t = a % b;
            a = b;
            b = t;
        }
        s += a;
    }
    return s;
}

// Freeze, zero and release every counter, with the events of perf.
static void start(void)
{
    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
}

// Read the other nine counters (all frozen by now) and print them all.
static int report(const char *run, uint32_t mcycle)
{
    uint32_t c[10];

    c[0] = mcycle;
    c[1] = CSRR(minstret);
    c[2] = CSRR(mhpmcounter3);
    c[3] = CSRR(mhpmcounter4);
    c[4] = CSRR(mhpmcounter5);
    c[5] = CSRR(mhpmcounter6);
    c[6] = CSRR(mhpmcounter7);
    c[7] = CSRR(mhpmcounter8);
    c[8] = CSRR(mhpmcounter9);
    c[9] = CSRR(mhpmcounter10);

    printf("perf: %s mcycle %u\n", run, (unsigned) c[0]);
    printf("perf: %s minstret %u\n", run, (unsigned) c[1]);
    for (int e = 1; e <= 8; e++)
        printf("perf: %s event %d %u\n", run, e, (unsigned) c[e + 1]);
    uint32_t partition = c[2] + c[5] + c[6] + c[7] + c[8] + c[9];
    printf("perf: %s mcycle - minstret = %u, events 1+4+5+6+7+8 = %u\n", run,
           (unsigned) (c[0] - c[1]), (unsigned) partition);
    return c[0] - c[1] == partition;
}

int main(void)
{
    uint32_t sum, mcycle;

    // A: freeze, then read mcycle (as perf does)
    start();
    CSRW(mcountinhibit, 0);
    sum = gcd_sum(16);
    __asm__ volatile(ZICSR_ON FREEZE_THEN_READ ZICSR_OFF
                     : "=&r"(mcycle)  // &: written before the input is read (B)
                     : "r"(INHIBIT_ALL));
    int exact = report("A", mcycle);
    printf("gcd sum: %u\n", (unsigned) sum);
    printf(
        "partition: mcycle - minstret %s the sum of events 1, 4, 5, 6, 7, 8\n",
        exact ? "equals" : "differs from");

    // B: the final csrw mcountinhibit one instruction later, after the read
    start();
    CSRW(mcountinhibit, 0);
    sum = gcd_sum(16);
    __asm__ volatile(ZICSR_ON READ_THEN_FREEZE ZICSR_OFF
                     : "=&r"(mcycle)  // &: written before the input is read (B)
                     : "r"(INHIBIT_ALL));
    report("B", mcycle);

    CSRW(mcountinhibit, 0);
    return exact ? 0 : 1;
}
