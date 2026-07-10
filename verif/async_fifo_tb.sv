`timescale 1ps/1ps

module tb #(
    parameter int WIDTH = 4,
    parameter int DEPTH = 8
);
    logic [WIDTH-1:0] rdata;
    logic wfull;
    logic rempty;
    logic almost_full;
    logic almost_empty;

    logic [WIDTH-1:0] wdata;
    logic winc;
    logic wclk;
    logic wrst_n;
    logic rinc;
    logic rclk;
    logic rrst_n;

    
    localparam int ADDR_WIDTH = $clog2(DEPTH);


    async_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (
        .rdata(rdata),
        .wfull(wfull),
        .rempty(rempty),
        .almost_full(almost_full),
        .almost_empty(almost_empty),
        .wdata(wdata),
        .winc(winc), 
        .wclk(wclk),
        .wrst_n(wrst_n),
        .rinc(rinc),
        .rclk(rclk),
        .rrst_n(rrst_n)
    );

    // clock generators
    int rclk_half = 5;
    int wclk_half = 5;
    always #(rclk_half) rclk = ~rclk;
    always #(wclk_half) wclk = ~wclk;

    // Scoreboard
    logic [WIDTH-1:0] ref_q [$];
    int ref_size;
    int err_count, write_count, read_count;
        
    always @(posedge wclk) begin
        if (winc && !wfull) begin
            ref_q.push_back(wdata);
            ref_size++;
            $display("%0t | WRITE | data=%0h", $time, wdata);
            write_count++;
        end
    end

    logic [WIDTH-1:0] expected;
    always @(posedge rclk) begin
        if (rinc && !rempty) begin
            if (ref_size == 0) begin
                $display("%0t | READ | FAIL | ref_q underflow (scoreboard bug)", $time);
                err_count++;
            end else begin
                expected = ref_q.pop_front();
                ref_size--;
                read_count++;
                if (rdata !== expected) begin
                    $display("%0t | READ | FAIL | got=%0h | expected=%0h", $time, rdata, expected);
                    err_count++;
                end else begin
                    $display("%0t | READ | PASS | got=%0h", $time, rdata);
                end
            end
        end
    end

    // Covergroups

    covergroup cg_write @(posedge wclk);
        cp_wfull : coverpoint wfull;
        cp_winc : coverpoint winc;
        cp_write_when_full : coverpoint (winc && wfull);
        cp_full_trans : coverpoint wfull {
            bins goes_full = (0 => 1);
            bins leaves_full = (1 => 0);
        }
        cp_wptr : coverpoint dut.wptr_handler_inst.wbin[ADDR_WIDTH:0];
        cp_wptr_addr_wrap : coverpoint dut.wptr_handler_inst.wbin[ADDR_WIDTH-1:0] {
            bins wrap = (DEPTH-1 => 0);
        }
        cp_wptr_msb_wrap : coverpoint dut.wptr_handler_inst.wbin[ADDR_WIDTH] {
            bins wrap_1 = (0 => 1);
            bins wrap_2 = (1 => 0);
        }
    endgroup

    covergroup cg_read @(posedge rclk);
        cp_rempty : coverpoint rempty;
        cp_rinc : coverpoint rinc;
        cp_read_when_empty : coverpoint (rinc && rempty);
        cp_empty_trans : coverpoint rempty {
            bins goes_empty   = (0 => 1);
            bins leaves_empty = (1 => 0);
        }
        cp_rptr : coverpoint dut.rptr_handler_inst.rbin[ADDR_WIDTH:0];
        cp_rptr_addr_wrap : coverpoint dut.rptr_handler_inst.rbin[ADDR_WIDTH-1:0] {
            bins wrap = (DEPTH-1 => 0);
        }
        cp_rptr_msb_wrap : coverpoint dut.rptr_handler_inst.rbin[ADDR_WIDTH] {
            bins wrap_1 = (0 => 1);
            bins wrap_2 = (1 => 0);
        }
    endgroup

    covergroup cg_fill_level @(posedge wclk);
        cp_level : coverpoint ref_size {
            bins empty = {0};
            bins low = {[1:DEPTH/4]};
            bins mid = {[DEPTH/4+1:3*DEPTH/4]};
            bins high = {[3*DEPTH/4+1:DEPTH-1]};
            bins full = {DEPTH};
        }
    endgroup

    covergroup cg_concurrent @(posedge wclk);
        cp_winc : coverpoint winc;
        cp_rinc : coverpoint rinc;
        cx_rw : cross cp_winc, cp_rinc;
    endgroup

    covergroup cg_clk_ratio @(posedge wclk);
        cp_wclk : coverpoint wclk_half {
            bins fast = {[1:3]};
            bins equal = {5};
            bins slow = {[6:10]};
        }
        cp_rclk : coverpoint rclk_half {
            bins fast = {[1:3]};
            bins equal = {5};
            bins slow = {[6:10]};
        }
        cx_ratio : cross cp_wclk, cp_rclk;
    endgroup

    // reset scenarios
    covergroup cg_wrst_n @(negedge wrst_n);
        cp_wfull_at_wrst : coverpoint wfull;
        cp_winc_at_wrst : coverpoint winc;
        cx_wrst : cross cp_winc_at_wrst, cp_wfull_at_wrst;
    endgroup
    covergroup cg_rrst_n @(negedge rrst_n);
        cp_rempty_at_rrst : coverpoint rempty;
        cp_rinc_at_rrst : coverpoint rinc;
        cx_rrst : cross cp_rinc_at_rrst, cp_rempty_at_rrst;
    endgroup

    cg_write cov_write = new();
    cg_read cov_read = new();
    cg_fill_level cov_fill_level = new();
    cg_concurrent cov_concurrent = new();
    cg_clk_ratio cov_clk_ratio = new();
    cg_wrst_n cov_wrst_n = new();
    cg_rrst_n cov_rrst_n = new();


    // SVA Properties

    property wfull_and_rempty;
        @(posedge wclk or posedge rclk) disable iff (!wrst_n || !rrst_n)
        !(wfull && rempty);
    endproperty
    assert property (wfull_and_rempty) else $error("%0t | SVA FAIL | wfull and rempty both high", $time);

    // wrst_n deasserts, wfull must clear within one wclk
    property rst_clears_wfull;
        @(posedge wclk)
        $rose(wrst_n) |=> !wfull;
    endproperty
    assert property (rst_clears_wfull)
        else $error("%0t | SVA FAIL | wfull not cleared after reset", $time);

    // rrst_n deasserts, rempty must set within one rclk
    property rst_sets_rempty;
        @(posedge rclk)
        $rose(rrst_n) |=> rempty;
    endproperty
    assert property (rst_sets_rempty)
        else $error("%0t | SVA FAIL | rempty not set after reset", $time);

    // binary write counter doesn't advance when wfull asserted
    property wbin_no_overflow;
        @(posedge wclk) disable iff (!wrst_n)
        wfull |=> $stable(dut.wptr_handler_inst.wbin);
    endproperty
    assert property (wbin_no_overflow)
        else $error("%0t | SVA FAIL | wbin overflowed when wfull asserted", $time);

    // binary read counter doesn't advance when rempty deasserted
    property rbin_no_underflow;
        @(posedge rclk) disable iff (!rrst_n)
        rempty |=> $stable(dut.rptr_handler_inst.rbin);
    endproperty
    assert property (rbin_no_underflow)
        else $error("%0t | SVA FAIL | rbin underflow when rempty deasserted", $time);

    // almost full and almost_empty flags must be asserted when fill level crosses threshold
    property almost_full_asserted;
        @(posedge wclk) disable iff (!wrst_n)
        (ref_size >= (DEPTH * 3) / 4) |=> almost_full;
    endproperty
    assert property (almost_full_asserted)
        else $error("%0t | SVA FAIL | almost_full not asserted when fill level >= 3/4", $time);

    property almost_empty_asserted;
        @(posedge rclk) disable iff (!rrst_n)
        (ref_size <= (DEPTH >> 2)) |=> almost_empty;
    endproperty
    assert property (almost_empty_asserted)
        else $error("%0t | SVA FAIL | almost_empty not asserted when fill level <= 1/4", $time);



    // Tasks

    task automatic wait_both(int cycles);
        repeat(cycles) @(posedge wclk);
        repeat(cycles) @(posedge rclk);
    endtask

    task automatic reset(int cycles = 4);
        wrst_n = 0;
        rrst_n = 0;
        ref_q.delete();
        ref_size = 0;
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

    task automatic drain_fifo();
        repeat(ref_size) read();
        wait_both(4);
    endtask

    // Test Scenarios
    task automatic test_reset_behavior();
        $display("\n=== TEST: Reset Behavior ===");
        reset(3);
        if (wfull) begin
            $display("FAIL: wfull high after reset"); 
            err_count++;
        end
        if (!rempty) begin
            $display("FAIL: rempty low after reset");
            err_count++;
        end
        $display("Flags: wfull=%0d rempty=%0d", wfull, rempty);
    endtask

    task automatic test_fill_drain();
        $display("\n=== TEST: Sequential Fill and Drain ===");
        reset();
        fill_fifo();
        $display("After fill: wfull=%0d rempty=%0d", wfull, rempty);
        drain_fifo();
        $display("After drain: wfull=%0d rempty=%0d", wfull, rempty);
        wait_both(2);
    endtask

    task automatic test_overflow();
        $display("\n=== TEST: Overflow (write when full) ===");
        reset();
        fill_fifo();
        $display("After fill: wfull=%0d rempty=%0d", wfull, rempty);
        repeat (4) write($urandom_range(0, (1<<WIDTH)-1));
        wait_both(2);
        $display("After overwrite: wfull=%0d rempty=%0d", wfull, rempty);
    endtask

    task automatic test_underflow();
        $display("\n=== TEST: Underflow (read when empty) ===");
        reset();
        drain_fifo();
        $display("After drain: wfull=%0d rempty=%0d", wfull, rempty);
        repeat (4) read();
        wait_both(2);
        $display("After underflow: wfull=%0d rempty=%0d", wfull, rempty);
    endtask

    task test_concurrent_rw(int read_clk = rclk_half, int write_clk = wclk_half);
        $display("\n=== TEST: Concurrent Read and Write ===");
        wclk_half = read_clk; rclk_half = write_clk;
        reset(4);
        fill_fifo(DEPTH/2);
        fork
            repeat(DEPTH * 2) write($urandom_range(0, (1<<WIDTH)-1));
            repeat(DEPTH * 2) read();
        join
        wait_both(6);
        wclk_half = 5; rclk_half = 5;
        wait_both(4);
    endtask

    



    // Test Sequences
    initial begin
        $display("=========================================");
        $display("  Async FIFO Testbench  WIDTH=%0d  DEPTH=%0d", WIDTH, DEPTH);
        $display("=========================================");
        // Initialize all TB-driven signals to known values
        wclk   = 0;
        rclk   = 0;
        wrst_n = 1;
        rrst_n = 1;
        winc   = 0;
        rinc   = 0;
        wdata  = '0;
        err_count = 0;

        // Start FSDB dump before stimulus so reset activity is visible in Verdi
        $fsdbDumpfile("novas.fsdb");
        $fsdbDumpvars(0, tb);

        test_reset_behavior();
        test_fill_drain();
        test_overflow();
        test_underflow();
        test_concurrent_rw();

        repeat ($urandom_range(1, 10)) test_concurrent_rw($urandom_range(1, 10), $urandom_range(1, 10));

        drain_fifo();
        wait_both(4);

        $display("\n=========================================");
        $display("  SIMULATION COMPLETE");
        $display("  Writes   = %0d", write_count);
        $display("  Reads    = %0d", read_count);
        $display("  Errors   = %0d", err_count);
        $display("  Unread   = %0d  (entries left in ref_q)", ref_size);
        $display("  Coverage:");
        $display("    write      = %.1f%%", cov_write.get_coverage());
        $display("    read       = %.1f%%", cov_read.get_coverage());
        $display("    fill level = %.1f%%", cov_fill_level.get_coverage());
        $display("    concurrent = %.1f%%", cov_concurrent.get_coverage());
        $display("    clk ratio  = %.1f%%", cov_clk_ratio.get_coverage());
        $display("    wrst_n     = %.1f%%", cov_wrst_n.get_coverage());
        $display("    rrst_n     = %.1f%%", cov_rrst_n.get_coverage());
        if (err_count == 0 && ref_size == 0)
            $display("  RESULT: ALL TESTS PASSED");
        else
            $display("  RESULT: FAILED (%0d errors, %0d unread)", err_count, ref_size);
        $display("=========================================");
        $finish;
    end

endmodule