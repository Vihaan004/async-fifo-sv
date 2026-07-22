`timescale 1ps/1ps
// Bug-injectable drop-in replacement for rtl/fifomem.sv
// Used only by the bug-injection runs of the DPI and class-based testbenches
module fifomem_bug #(
    parameter int WIDTH = 8,
    parameter int ADDR_WIDTH = 4
)(
    output logic [WIDTH-1:0] rdata,
    input logic [WIDTH-1:0] wdata,
    input logic [ADDR_WIDTH-1:0] waddr, raddr,
    input logic wclken, wfull, wclk
);

    localparam int DEPTH = 1 << ADDR_WIDTH;

    logic [WIDTH-1:0] mem [0:DEPTH-1];

    assign rdata = mem[raddr];

    bit inject_bug = 0;
    int drop_every = 3;
    int write_count;

    initial begin
        if ($test$plusargs("inject_bug")) begin
            inject_bug = 1;
            void'($value$plusargs("drop_every=%d", drop_every));
            $display("fifomem_bug: bug injection ON, dropping every %0d write(s)", drop_every);
        end
    end

    always_ff @(posedge wclk) begin
        if (wclken && !wfull) begin
            write_count <= write_count + 1;
            if (inject_bug && ((write_count + 1) % drop_every == 0)) begin
                $display("%0t | fifomem_bug | BUG | dropped write #%0d (data=0x%0h)", $time, write_count + 1, wdata);
            end else begin
                mem[waddr] <= wdata;
            end
        end
    end

endmodule
