# Async Fifo Verificatin Testplan

## Objective
Ensure this implementation of an asynchronous FIFO is functionally correct under various scenarios including different clock frequencies, stress conditions, and edge cases while maintaining data integrity. 

## Specs

### Signals

### Behaviour
- Writes occur on posedge wclk when winc is high and wfull is low.
- Reads occur on posedge rclk when rinc is high and rempty is low.
- Reset clears the FIFO and sets wfull and rempty flags appropriately.
- Flags are synchronized across clock domains. 

## Test Cases

### Reset Functionality
- Verify FIFO initilizes correctly after reset in both clock domains. 
- Assert rst_n for a few cycles of both wclk and rclk, then deassert.
- Check: wfull = 0 and rempty = 1 post reset.
- rdata is undefined.
- Coverage: Reset with both clocks active, one clock stopped. 

### Basic Read and Write
- Confirm single write and read across clock domains. 
- Write one data item on wclk with winc, read it back on rclk with rinc.
- Check: rempty = 0 after write and sync delay. rdata matches wdata after read. rempty = 1. 
- Coverage: Single write/read with wclk faster/slower than rclk.

### Full and Empty Flags
- Ensure FIFO signals full and empty conditions correctly.
- Continuous write until FIFO is full on wclk. 
- Check: wfull = 1 on final write, rempty = 0 always after first write.
- Continuous read until FIFO is empty on rclk.
- Check: rempty = 1 on final read, wfull = 0 always after first read.
- Coverage: wfull and rempty asserted with different clock frequencies.

### Concurrent Read and Write
- Validate FIFO handles simultaneous read and write operations correctly.
- Perform continuous writes on wclk while performing continuous reads on rclk.
- Vary rates (ratios) of wclk and rclk.
- Check: data integrity, order or write and read data matches, flag timings. 
- Coverage: write/read overlap, metastable edge cases. 

### Boundary Conditions
- Test edge cases near full and empty states.
- Write when wfull = 1. Read when rempty = 1.
- Check: Write when full is ignored, read when empty returns undefined or last valid data. Flags remain correct.
- Coverage: Overwrite/underflow attempts. 

### Randomize Read and Write
- Test mixed operations with asynchronous clocks. 
- Randomly assert winc and rinc with random data and clock frequencies. 
- Check: data integrity across domains, full/empty flags update with CDC delays. 
- Coverage: Random occupancy (depth) and clock frequency combinations.  

### Reset During Operation
- Verify FIFO behavior when reset is asserted during active read/write operations.
- Randomly assert rst_n while performing continuous writes and reads.
- Check: FIFO resets correctly, flags update, and no data corruption occurs.
- Coverage: Reset during various occupancy levels and clock frequencies.

### Clock Frequency Extremes
- Ensure correct functionality with extreme clock frequency ratios.
- Test with wclk much faster than rclk and vice versa.
- Check: data integrity, flag correctness, and timing under these conditions.
- Coverage: Extreme frequency ratios (e.g., 10:1, 1:10).

### Clock Domain Crossing
- Synchronizer latency — after a write, rempty should not de-assert until ≥ 2 rclk cycles have passed (verifying the sync delay is honored, not bypassed)
- Gray code single-bit transition — at every pointer increment, verify only 1 bit changes; this is what makes the 2-FF sync safe (no multi-bit glitch)
- Bubble test — write exactly 1 item and measure how many rclk cycles until rempty falls; this characterizes your sync latency
- Flag glitch detection — assert that wfull and rempty never pulse spuriously (1-cycle glitches that would indicate a non-Gray-coded pointer leaked through)

