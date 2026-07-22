`timescale 1ps/1ps

// One interface per clock domain, matching the DUT's independent wclk/rclk sides.

interface fifo_write_if #(parameter int WIDTH = 8) (input logic wclk);
    logic wrst_n;
    logic [WIDTH-1:0] wdata;
    logic winc;
    logic wfull;
    logic almost_full;
endinterface

interface fifo_read_if #(parameter int WIDTH = 8) (input logic rclk);
    logic rrst_n;
    logic rinc;
    logic [WIDTH-1:0] rdata;
    logic rempty;
    logic almost_empty;
endinterface
