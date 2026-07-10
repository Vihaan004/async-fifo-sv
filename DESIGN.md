# Asynchronous FIFO Design Specification

## 1. Overview

This FIFO moves data between two unrelated clock domains, a write side (`wclk`) and a read side (`rclk`), with independent resets (`wrst_n`, `rrst_n`). It follows the architecture described by Cummings [1]: Gray-coded read and write pointers, each synchronized into the other clock domain with a 2-flop synchronizer, and full/empty flags derived from comparing the local pointer against the synchronized remote pointer. `almost_full` and `almost_empty` threshold flags are added on top of that base design.

## 2. Interface

| Signal | Direction | Width | Clock domain | Description |
|---|---|---|---|---|
| `wdata` | in | `WIDTH` | write | data to enqueue |
| `winc` | in | 1 | write | write enable |
| `wclk` | in | 1 | write | write clock |
| `wrst_n` | in | 1 | write | active-low write-domain reset |
| `wfull` | out | 1 | write | FIFO full, writes ignored while asserted |
| `almost_full` | out | 1 | write | fill level >= 3/4 depth |
| `rdata` | out | `WIDTH` | read | data at the head of the FIFO |
| `rinc` | in | 1 | read | read enable |
| `rclk` | in | 1 | read | read clock |
| `rrst_n` | in | 1 | read | active-low read-domain reset |
| `rempty` | out | 1 | read | FIFO empty, `rdata` invalid |
| `almost_empty` | out | 1 | read | fill level <= 1/4 depth |

Parameters: `WIDTH` (data width) and `DEPTH` (entry count). `DEPTH` must be a power of two, since `ADDR_WIDTH = $clog2(DEPTH)` and the pointer wraparound logic assumes an exact power-of-two depth (this is not enforced with a static assertion in the current RTL).

## 3. Micro-architecture

Five submodules, instantiated in `async_fifo.sv`:

- `fifomem`: the `DEPTH x WIDTH` storage array. Write port is synchronous (`mem[waddr] <= wdata` on `posedge wclk`, gated by `winc & !wfull`). Read port is combinational (`rdata = mem[raddr]`), matching the simple asynchronous-read FIFO memory model in [1].
- `wptr_handler`: maintains the write pointer, generates `wfull` and `almost_full`.
- `rptr_handler`: maintains the read pointer, generates `rempty` and `almost_empty`.
- `sync_r2w`: 2-flop synchronizer, clocked by `wclk`, brings the read pointer into the write domain.
- `sync_w2r`: 2-flop synchronizer, clocked by `rclk`, brings the write pointer into the read domain.

Only the Gray-coded pointers cross clock domains. Each crossing goes through its own dedicated 2-flop synchronizer.

## 4. Gray-code pointers

Both pointers are kept in two forms: a binary counter (`wbin`/`rbin`) used to index the memory, and its Gray-coded equivalent (`wptr`/`rptr`) used for the cross-domain comparison. Both are `ADDR_WIDTH + 1` bits wide, one bit wider than needed to address `DEPTH` locations. That extra MSB tracks how many times each pointer has wrapped around the memory array and is what lets the full/empty comparison distinguish "pointers equal, FIFO empty" from "pointers equal mod DEPTH, FIFO full."

Gray coding guarantees that a pointer changes by exactly one bit per increment. That is what makes it safe to sample with a plain 2-flop synchronizer: a binary counter can change several bits at once, and a synchronizer sampling it mid-transition could catch an arbitrary intermediate value: with Gray code, the sampled value is always either the old pointer or the new one [1].

## 5. Synchronizers

`sync_r2w` and `sync_w2r` (`rtl/synchronizers.sv`) are both plain 2-flop synchronizers: two back-to-back registers clocked by the destination domain, no combinational logic in between. This is the standard mitigation for metastability at a clock domain crossing, and is only safe here because the signal being synchronized (the Gray pointer) is guaranteed single-bit-per-cycle by construction (Section 4). Synchronizer latency is 2 destination-clock cycles, so a fill/drain event on one side is visible on the other side roughly 2 cycles later, plus edge alignment.

## 6. Full and empty flag generation

Both flags are registered, computed one cycle ahead as a `_val` signal and latched on the next clock edge, exactly as in [1]. This makes them free of combinational glitches and makes them depend only on internal pointer state rather than directly on `winc`/`rinc` in the same cycle (see Section 9).

**Empty** (`rptr_handler.sv`): the FIFO is empty when the next read pointer would equal the synchronized write pointer.

```
rempty_val = (rgray_next == wptr_sync)
```

**Full** (`wptr_handler.sv`): the FIFO is full when the next write pointer, Gray-coded, equals the synchronized read pointer with its top two bits inverted. The two-bit inversion is what distinguishes the full condition from the empty condition when the lower bits of both pointers match [1].

```
wfull_val = (wgray_next == {~rptr_sync[N:N-1], rptr_sync[N-2:0]})   // N = ADDR_WIDTH
```

## 7. Almost-full / almost-empty

These thresholds are not part of the base Cummings design; they were added to satisfy the lab's status-flag requirement. Each handler computes a fill level and compares it against a fixed threshold:

```
almost_full_val  = (fill_count >= (DEPTH * 3) >> 2)   // >= 3/4 depth
almost_empty_val = (fill_count <= (DEPTH >> 2))        // <= 1/4 depth
```

`fill_count` is derived from the binary (non-Gray) pointers, one local and one converted back from the synchronized Gray pointer of the other domain (`gray_to_bin`). Both are `ADDR_WIDTH + 1` bits wide, so a plain unsigned subtraction between them wraps modulo `2 * DEPTH`, which is exactly the range the extended pointers span. That means `fill_count = wptr_bin - rptr_bin` (or the mirror for the read side) is correct as a single unqualified subtraction; no case split on which pointer is numerically larger is needed. An earlier version of this logic branched on `wptr_bin >= rptr_bin` and subtracted from `DEPTH` in the else branch instead of `2 * DEPTH`, which undercounts the fill level by `DEPTH` in exactly the cases where the two pointers' wrap bits disagree. That bug was caught by the `almost_full_asserted` SVA property in `verif/async_fifo_tb.sv` (fill level >= 3/4 depth without `almost_full` asserted) and is fixed in the current RTL.

Because the remote pointer used here has already been through a 2-cycle synchronizer, `fill_count` is a slightly stale, conservative estimate of true occupancy, consistent with any CDC-based level indicator.

## 8. Reset

`wrst_n` and `rrst_n` are independent and asynchronous-assert / synchronous-deassert within each domain. On reset, both pointers and their synchronizer stages clear to 0, `wfull` clears, and `rempty` sets. Because the two resets are independent, `async_fifo` does not guarantee a consistent state if only one domain is reset while the other keeps running; both are expected to be asserted together for a full FIFO reset.

## 9. Mealy or Moore?

`wfull` and `rempty` are **Moore-style** outputs. Both are registered (Section 6) and are a function of the current pointer state alone, not combinationally of `winc`/`rinc` in the same cycle. Driving `winc` while `wfull` is already asserted does not change `wfull` in that same cycle; the flag only updates on the next clock edge, based on the pointer values already latched. The same is true for `rempty` with respect to `rinc`.

## 10. Verification summary

Covered in detail in `verif/testplan.md`. In short: a queue-based scoreboard checks every read against the corresponding write across independently randomized `wclk`/`rclk` ratios, SVA properties check reset behavior, mutual exclusion of `wfull`/`rempty`, no pointer advance while full/empty, and correct `almost_full`/`almost_empty` thresholds, and covergroups track fill-level bins, full/empty transitions, and concurrent read/write activity. The bug described in Section 7 was found this way: the scoreboard reported zero data-integrity errors throughout, but the `almost_full` SVA property caught the threshold miscalculation directly.

## References

1. Clifford E. Cummings, "Simulation and Synthesis Techniques for Asynchronous FIFO Design," SNUG (Synopsys Users Group) 2002, San Jose, CA. [sunburst-design.com/papers/CummingsSNUG2002SJ_FIFO1.pdf](http://www.sunburst-design.com/papers/CummingsSNUG2002SJ_FIFO1.pdf)
