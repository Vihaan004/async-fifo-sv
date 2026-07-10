`timescale 1ps/1ps
module sync_r2w #(
    parameter int ADDR_WIDTH = 4
)(
    input logic [ADDR_WIDTH:0] rptr,
    input logic wclk, wrst_n,
    output logic [ADDR_WIDTH:0] rptr_sync
);

    logic [ADDR_WIDTH:0] rptr_meta;

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            {rptr_sync, rptr_meta} <= '0;
        end else begin
            {rptr_sync, rptr_meta} <= {rptr_meta, rptr};
        end
    end

endmodule



module sync_w2r #(
    parameter int ADDR_WIDTH = 4
)(
    input logic [ADDR_WIDTH:0] wptr,
    input logic rclk, rrst_n,
    output logic [ADDR_WIDTH:0] wptr_sync
);

    logic [ADDR_WIDTH:0] wptr_meta;

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            {wptr_sync, wptr_meta} <= '0;
        end else begin
            {wptr_sync, wptr_meta} <= {wptr_meta, wptr};
        end
    end

endmodule