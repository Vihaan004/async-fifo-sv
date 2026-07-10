`timescale 1ps/1ps
module fifomem #(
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

    always_ff @(posedge wclk) begin
       if (wclken && !wfull) begin
        mem[waddr] <= wdata;
       end 
    end

endmodule