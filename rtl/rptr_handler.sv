`timescale 1ps/1ps
module rptr_handler #(
    parameter int ADDR_WIDTH = 4
)(
    output logic rempty,
    output logic almost_empty,
    output logic [ADDR_WIDTH-1:0] raddr,
    output logic [ADDR_WIDTH:0] rptr,
    input logic [ADDR_WIDTH:0] wptr_sync,
    input logic rinc, rclk, rrst_n
);

    logic [ADDR_WIDTH:0] rbin;
    logic [ADDR_WIDTH:0] rbin_next, rgray_next;
    logic rempty_val, almost_empty_val;

    localparam int DEPTH = 1 << ADDR_WIDTH;
    localparam int ALMOST_EMPTY_THRESH = DEPTH >> 2; // 1/4 depth

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            {rbin, rptr} <= '0;
        end else begin
            {rbin, rptr} <= {rbin_next, rgray_next};
        end
    end

    assign raddr = rbin[ADDR_WIDTH-1:0];
    assign rbin_next = rbin + (rinc & ~rempty);
    assign rgray_next = (rbin_next >> 1) ^ rbin_next;

    assign rempty_val = (rgray_next == wptr_sync);
    
    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            rempty <= 1'b1;
            almost_empty <= 1'b1;
        end else begin
            rempty <= rempty_val;
            almost_empty <= almost_empty_val;
        end
    end

    always_comb begin
        logic [ADDR_WIDTH:0] wptr_bin, rptr_bin;
        logic [ADDR_WIDTH:0] fill_count;

        wptr_bin = gray_to_bin(wptr_sync);
        rptr_bin = rbin;

        // (ADDR_WIDTH+1)-bit unsigned subtraction wraps modulo 2*DEPTH,
        // matching the range of the extended binary pointers.
        fill_count = wptr_bin - rptr_bin;
        almost_empty_val = (fill_count <= ALMOST_EMPTY_THRESH);
    end


    function automatic logic [ADDR_WIDTH:0] gray_to_bin(input logic [ADDR_WIDTH:0] gray);
        logic [ADDR_WIDTH:0] bin;
        bin[ADDR_WIDTH] = gray[ADDR_WIDTH];
        for (int i = ADDR_WIDTH - 1; i >= 0; i--) begin
            bin[i] = bin[i + 1] ^ gray[i];
        end
        return bin;
    endfunction

endmodule

