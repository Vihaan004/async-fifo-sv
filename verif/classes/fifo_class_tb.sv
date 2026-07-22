`timescale 1ps/1ps

/** 
Class-based testbench. Two interfaces connect to the DUT, a
monitor per clock domain builds transactions and posts them to a shared mailbox, and a scoreboard class pulls from that mailbox and checks against a SystemVerilog reference queue. 
**/

import fifo_txn_pkg::*;

module fifo_class_tb;

    localparam int WIDTH = 8;
    localparam int DEPTH = 16;

    logic wclk, rclk;
    int wclk_half = 5;
    int rclk_half = 5;
    always #(wclk_half) wclk = ~wclk;
    always #(rclk_half) rclk = ~rclk;

    fifo_write_if #(.WIDTH(WIDTH)) write_if (.wclk(wclk));
    fifo_read_if #(.WIDTH(WIDTH)) read_if (.rclk(rclk));

    async_fifo_bug #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (
        .rdata(read_if.rdata),
        .wfull(write_if.wfull),
        .rempty(read_if.rempty),
        .almost_full(write_if.almost_full),
        .almost_empty(read_if.almost_empty),
        .wdata(write_if.wdata),
        .winc(write_if.winc),
        .wclk(wclk),
        .wrst_n(write_if.wrst_n),
        .rinc(read_if.rinc),
        .rclk(rclk),
        .rrst_n(read_if.rrst_n)
    );

    mailbox #(fifo_transaction) txn_mbx;
    fifo_write_monitor wmon;
    fifo_read_monitor rmon;
    fifo_scoreboard sb;

    initial begin
        txn_mbx = new();
        wmon = new(write_if, txn_mbx);
        rmon = new(read_if, txn_mbx);
        sb = new(txn_mbx);
        fork
            wmon.run();
            rmon.run();
            sb.run();
        join_none
    end

    task automatic wait_both(int cycles);
        repeat(cycles) @(posedge wclk);
        repeat(cycles) @(posedge rclk);
    endtask

    task automatic reset(int cycles = 4);
        write_if.wrst_n = 0;
        read_if.rrst_n = 0;
        fork
            repeat(cycles) @(posedge wclk);
            repeat(cycles) @(posedge rclk);
        join
        @(negedge wclk); write_if.wrst_n = 1;
        @(negedge rclk); read_if.rrst_n = 1;
        wait_both(2);
    endtask

    task automatic write(input logic [WIDTH-1:0] data);
        @(negedge wclk);
        write_if.wdata = data;
        write_if.winc = 1;
        @(posedge wclk);
        @(negedge wclk);
        write_if.winc = 0;
    endtask

    task automatic read();
        @(negedge rclk);
        read_if.rinc = 1;
        @(posedge rclk);
        @(negedge rclk);
        read_if.rinc = 0;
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
        $display("  FIFO Class-Based Testbench  WIDTH=%0d  DEPTH=%0d", WIDTH, DEPTH);
        if ($test$plusargs("inject_bug"))
            $display("  Mode: BUG INJECTION");
        else
            $display("  Mode: CLEAN");
        $display("=========================================");

        wclk = 0; rclk = 0;
        write_if.wdata = '0; write_if.winc = 0; read_if.rinc = 0;

        $fsdbDumpfile("novas.fsdb");
        $fsdbDumpvars(0, fifo_class_tb);

        reset(3);
        fill_fifo();
        drain_fifo();

        reset(3);
        fill_fifo(DEPTH/2);
        fork
            repeat(DEPTH*2) write($urandom_range(0, (1<<WIDTH)-1));
            repeat(DEPTH*2) read();
        join
        wait_both(6);
        drain_fifo(DEPTH);

        wait_both(4);

        $display("=========================================");
        $display("  Writes checked = %0d", sb.write_count);
        $display("  Reads checked  = %0d", sb.read_count);
        $display("  Errors         = %0d", sb.err_count);
        if (sb.err_count == 0)
            $display("  RESULT: ALL CHECKS PASSED");
        else
            $display("  RESULT: FAILED (%0d errors)", sb.err_count);
        $display("=========================================");
        $finish;
    end

endmodule
