# Asynchronous FIFO

A parameterized asynchronous FIFO in SystemVerilog, using Gray-coded pointers and two-flop synchronizers for safe clock domain crossing. Includes a self-checking testbench with a scoreboard, SVA assertions, and functional coverage.

The core architecture follows Clifford E. Cummings' classic paper on asynchronous FIFO design (see [References](#references)). `almost_full` and `almost_empty` threshold flags are an addition on top of that base design.

## Features

- Parameterized data width (`WIDTH`) and depth (`DEPTH`, must be a power of 2)
- Independent read and write clock domains, each with its own reset
- Gray-coded read/write pointers, synchronized across domains with 2-flop synchronizers
- Registered `wfull` / `rempty` flags, glitch-free by construction
- `almost_full` (fill level >= 3/4 depth) and `almost_empty` (fill level <= 1/4 depth)

## Files

```
rtl/
  async_fifo.sv      top-level module, wires the submodules together
  fifomem.sv         dual-port memory array (synchronous write, async read)
  wptr_handler.sv    write pointer, wfull, almost_full
  rptr_handler.sv    read pointer, rempty, almost_empty
  synchronizers.sv   sync_r2w / sync_w2r: 2-flop CDC synchronizers
verif/
  async_fifo_tb.sv   self-checking testbench (scoreboard, SVA, coverage)
  testplan.md        test plan and coverage goals
DESIGN.md            design spec with citations
Makefile             VCS/Verdi build and simulation targets
```

## Verification

The testbench (`verif/async_fifo_tb.sv`) checks correctness three ways:

- **Scoreboard**: a reference queue tracks every write and checks it against the corresponding read, across independent, unrelated `wclk`/`rclk` frequencies.
- **SVA assertions**: reset behavior, `wfull`/`rempty` mutual exclusion, pointer stall-on-full/empty, and threshold-correct `almost_full`/`almost_empty`.
- **Functional coverage**: fill-level bins, full/empty transitions, concurrent read/write crossing, and clock frequency ratio combinations.

See `verif/testplan.md` for the full test plan.

## References

1. Clifford E. Cummings, "Simulation and Synthesis Techniques for Asynchronous FIFO Design," SNUG (Synopsys Users Group) 2002, San Jose, CA. [sunburst-design.com/papers/CummingsSNUG2002SJ_FIFO1.pdf](http://www.sunburst-design.com/papers/CummingsSNUG2002SJ_FIFO1.pdf)
