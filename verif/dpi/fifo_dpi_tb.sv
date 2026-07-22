`timescale 1ps/1ps
/** DPI-based verification. A C golden model (verif/dpi/fifo_model.c)
is called from the checker below on every winc/rinc pin toggle and
compared against the DUT. Independent of the SV scoreboard in
async_fifo_tb.sv.
The DUT instantiated here is async_fifo_bug (verif/common/), a drop-in
stand-in for rtl/async_fifo.sv that adds a plusarg-gated dropped-write
bug. With +inject_bug absent it behaves identically to the real design.
**/
module fifo_dpi_checker #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 16
)(
    input logic wclk, wrst_n, winc, wfull,
    input logic [WIDTH-1:0] wdata,
    input logic rclk, rrst_n, rinc, rempty,
    input logic [WIDTH-1:0] rdata
);

    import "DPI-C" function void fifo_init(int depth);
    import "DPI-C" function int fifo_push(int data);
    import "DPI-C" function int fifo_pop();
    import "DPI-C" function int fifo_is_empty();
    import "DPI-C" function int fifo_is_full();

    int push_count, pop_count, err_count;

    initial fifo_init(DEPTH);

    // Data path check: every accepted write/read is pushed/popped through
    // the golden model and compared against the DUT in the same cycle.
    always @(posedge wclk) begin
        if (wrst_n && winc && !wfull) begin
            push_count++;
            if (!fifo_push(wdata))
                $error("%0t | DPI | WRITE MISMATCH | golden model reports full but DUT accepted wdata=0x%0h", $time, wdata);
        end
    end

    logic [WIDTH-1:0] popped;
    always @(posedge rclk) begin
        if (rrst_n && rinc && !rempty) begin
            pop_count++;
            popped = fifo_pop();
            if (popped !== rdata) begin
                err_count++;
                $error("%0t | DPI | READ MISMATCH | dut=0x%0h golden=0x%0h", $time, rdata, popped);
            end else begin
                $display("%0t | DPI | READ OK | data=0x%0h", $time, rdata);
            end
        end
    end

    // Flag check: called explicitly by the stimulus at settle points, not
    // every cycle. wfull/rempty depend on a pointer synced across the
    // opposite clock domain (2-flop synchronizer), so comparing them
    // mid-burst against an instantaneous golden count would produce false
    // mismatches during that synchronization latency. Checking only after
    // the stimulus has let both clocks idle removes that ambiguity.
    task automatic check_flags(string label);
        if (fifo_is_full() != wfull) begin
            err_count++;
            $error("%0t | DPI | %s | wfull MISMATCH | dut=%0b golden=%0b", $time, label, wfull, fifo_is_full());
        end else begin
            $display("%0t | DPI | %s | wfull OK (%0b)", $time, label, wfull);
        end
        if (fifo_is_empty() != rempty) begin
            err_count++;
            $error("%0t | DPI | %s | rempty MISMATCH | dut=%0b golden=%0b", $time, label, rempty, fifo_is_empty());
        end else begin
            $display("%0t | DPI | %s | rempty OK (%0b)", $time, label, rempty);
        end
    endtask

endmodule

module fifo_dpi_tb;

    localparam int WIDTH = 8;
    localparam int DEPTH = 16;

    logic [WIDTH-1:0] rdata;
    logic wfull, rempty, almost_full, almost_empty;
    logic [WIDTH-1:0] wdata;
    logic winc, wclk, wrst_n;
    logic rinc, rclk, rrst_n;

    int wclk_half = 5;
    int rclk_half = 5;
    always #(wclk_half) wclk = ~wclk;
    always #(rclk_half) rclk = ~rclk;

    async_fifo_bug #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (
        .rdata(rdata), .wfull(wfull), .rempty(rempty),
        .almost_full(almost_full), .almost_empty(almost_empty),
        .wdata(wdata), .winc(winc), .wclk(wclk), .wrst_n(wrst_n),
        .rinc(rinc), .rclk(rclk), .rrst_n(rrst_n)
    );

    fifo_dpi_checker #(.WIDTH(WIDTH), .DEPTH(DEPTH)) checker (
        .wclk(wclk), .wrst_n(wrst_n), .winc(winc), .wfull(wfull), .wdata(wdata),
        .rclk(rclk), .rrst_n(rrst_n), .rinc(rinc), .rempty(rempty), .rdata(rdata)
    );

    task automatic wait_both(int cycles);
        repeat(cycles) @(posedge wclk);
        repeat(cycles) @(posedge rclk);
    endtask

    task automatic reset(int cycles = 4);
        wrst_n = 0;
        rrst_n = 0;
        fork
            repeat(cycles) @(posedge wclk);
            repeat(cycles) @(posedge rclk);
        join
        @(negedge wclk); wrst_n = 1;
        @(negedge rclk); rrst_n = 1;
        wait_both(2);
    endtask

    task automatic write(input logic [WIDTH-1:0] data);
        @(negedge wclk);
        wdata = data;
        winc = 1;
        @(posedge wclk);
        @(negedge wclk);
        winc = 0;
    endtask

    task automatic read();
        @(negedge rclk);
        rinc = 1;
        @(posedge rclk);
        @(negedge rclk);
        rinc = 0;
    endtask

    task automatic fill_fifo(int depth = DEPTH);
        repeat(depth) write($urandom_range(0, (1<<WIDTH)-1));
        wait_both(4);
    endtask

    task automatic drain_fifo(int count = DEPTH);
        repeat(count) read();
        wait_both(4);
    endtask

    initial begin
        $display("=========================================");
        $display("  FIFO DPI Testbench  WIDTH=%0d  DEPTH=%0d", WIDTH, DEPTH);
        if ($test$plusargs("inject_bug"))
            $display("  Mode: BUG INJECTION");
        else
            $display("  Mode: CLEAN");
        $display("=========================================");

        wclk = 0; rclk = 0;
        wdata = '0; winc = 0; rinc = 0;

        $fsdbDumpfile("novas.fsdb");
        $fsdbDumpvars(0, fifo_dpi_tb);

        reset(3);
        checker.check_flags("after reset");

        fill_fifo();
        checker.check_flags("after fill");

        drain_fifo();
        checker.check_flags("after drain");

        // concurrent read/write, then settle
        reset(3);
        fill_fifo(DEPTH/2);
        fork
            repeat(DEPTH*2) write($urandom_range(0, (1<<WIDTH)-1));
            repeat(DEPTH*2) read();
        join
        wait_both(6);
        checker.check_flags("after concurrent rw");

        drain_fifo(DEPTH);

        $display("=========================================");
        $display("  Writes checked = %0d", checker.push_count);
        $display("  Reads checked  = %0d", checker.pop_count);
        $display("  Errors         = %0d", checker.err_count);
        if (checker.err_count == 0)
            $display("  RESULT: ALL CHECKS PASSED");
        else
            $display("  RESULT: FAILED (%0d errors)", checker.err_count);
        $display("=========================================");
        $finish;
    end

endmodule
