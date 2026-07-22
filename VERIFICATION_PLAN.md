# Verification Plan for Asynchronous FIFO

> Plan for verification of the async FIFO in `rtl/`. Defines the testbench architecture, the stimulus and coverage plan, and the checking plan for this design.

## Testbench Architecture and Strategy

```mermaid
flowchart LR
    WS[Write stimulus] --> WD[Write driver]
    RS[Read stimulus] --> RD[Read driver]
    WD -->|wdata, winc| DUT[async_fifo DUT]
    RD -->|rinc| DUT
    DUT -->|rdata, wfull, rempty,<br/>almost_full, almost_empty| SB[Scoreboard]
    DUT --> SVA[SVA assertions]
    DUT --> DPI[DPI golden model checker]
    SB --> COV[Functional coverage]
    SVA --> COV
    DPI --> COV
```

Driver and monitor are combined here: one process per clock domain both drives stimulus and observes the DUT. The checker layer has two independent paths, a SystemVerilog scoreboard and a C golden model reached through DPI. Two independently coded checkers agreeing. 

### Methodology

Directed test sequences, one per scenario: reset, fill, drain, overflow, underflow, concurrent read/write. Data values and clock ratios are randomized within each sequence for extra stress coverage. No constrained-random stimulus generation, no formal verification. The FIFO's protocol is simple and fully enumerable, so directed scenarios with light randomization enough.

### Sign-off criteria

- Scoreboard reports zero mismatches and zero unread entries left at the end of a run.
- Zero SVA assertion failures.
- All coverage bins hit, or any gap explicitly called out and justified.
- DPI checker reports zero mismatches on a clean run, and at least one mismatch with the bug-injection plusarg enabled.

## Stimulus and Coverage Plan

Scenarios to cover:

- Reset in both clock domains, including reset mid-operation.
- Basic single write and single read across domains.
- Fill to full, drain to empty.
- Write when full, read when empty.
- Concurrent read and write.
- Randomized clock ratios, including extreme ratios.
- Randomized data values throughout.

Coverage goals:

- Write and read pointer wrap.
- Fill level bins (empty, low, mid, high, full).
- Full/empty transitions.
- Concurrent read/write cross coverage.
- Clock ratio cross coverage.
- Reset asserted at different fill levels.

Detailed test-cases in [`TESTPLAN.md`](TESTPLAN.md).

Once the checkers exist, the same stimulus runs again with a bug injected (drop every Nth write, controlled by a plusarg) to confirm both checkers catch it.

## Checking Plan

Checks to implement:

- Data ordering and integrity: scoreboard with a reference queue, compare every read against the oldest unread write.
- `wfull` and `rempty` are never both high.
- Reset clears `wfull` and sets `rempty` in both domains.
- Write pointer does not advance while `wfull` is high; read pointer does not advance while `rempty` is high.
- `almost_full` and `almost_empty` assert at the correct fill-level thresholds.
- DPI checker: independent C model tracks push/pop/is_empty/is_full state, compared against DUT signals on every `winc`/`rinc` toggle.
- Fault injection: with the bug enabled, at least one check must fail for sanity.

