`timescale 1ps/1ps
// Same structure as rtl/async_fifo.sv, with fifomem_bug swapped in for fifomem
// Used only by bug-injection test runs
module async_fifo_bug #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 16
)(
    output logic [WIDTH-1:0] rdata,
    output logic wfull,
    output logic rempty,
    output logic almost_full,
    output logic almost_empty,

    input logic [WIDTH-1:0] wdata,
    input logic winc,
    input logic wclk,
    input logic wrst_n,
    input logic rinc,
    input logic rclk,
    input logic rrst_n
);

    localparam int ADDR_WIDTH = $clog2(DEPTH);

    logic [ADDR_WIDTH-1:0] waddr, raddr;
    logic [ADDR_WIDTH:0] wptr, rptr, wptr_sync, rptr_sync;

    fifomem_bug #(.WIDTH(WIDTH), .ADDR_WIDTH(ADDR_WIDTH)) fifomem_inst (
        .rdata(rdata),
        .wdata(wdata),
        .waddr(waddr),
        .raddr(raddr),
        .wclken(winc),
        .wfull(wfull),
        .wclk(wclk)
    );

    rptr_handler #(.ADDR_WIDTH(ADDR_WIDTH)) rptr_handler_inst(
        .rempty(rempty),
        .almost_empty(almost_empty),
        .raddr(raddr),
        .rptr(rptr),
        .wptr_sync(wptr_sync),
        .rinc(rinc),
        .rclk(rclk),
        .rrst_n(rrst_n)
    );

    wptr_handler #(.ADDR_WIDTH(ADDR_WIDTH)) wptr_handler_inst(
        .wfull(wfull),
        .almost_full(almost_full),
        .waddr(waddr),
        .wptr(wptr),
        .rptr_sync(rptr_sync),
        .winc(winc),
        .wclk(wclk),
        .wrst_n(wrst_n)
    );

    sync_r2w #(.ADDR_WIDTH(ADDR_WIDTH)) sync_r2w_inst (
        .rptr(rptr),
        .wclk(wclk),
        .wrst_n(wrst_n),
        .rptr_sync(rptr_sync)
    );

    sync_w2r #(.ADDR_WIDTH(ADDR_WIDTH)) sync_w2r_inst (
        .wptr(wptr),
        .rclk(rclk),
        .rrst_n(rrst_n),
        .wptr_sync(wptr_sync)
    );

endmodule
