`timescale 1ps/1ps
module wptr_handler #(
    parameter int ADDR_WIDTH = 4
)(
    output logic wfull,
    output logic almost_full,
    output logic [ADDR_WIDTH-1:0] waddr,
    output logic [ADDR_WIDTH:0] wptr,
    input logic [ADDR_WIDTH:0] rptr_sync,
    input logic winc, wclk, wrst_n
);

    logic [ADDR_WIDTH:0] wbin;
    logic [ADDR_WIDTH:0] wbin_next, wgray_next;
    logic wfull_val, almost_full_val;

    localparam int DEPTH = 1 << ADDR_WIDTH;
    localparam int ALMOST_FULL_THRESH = (DEPTH * 3) >> 2; // 3/4 depth

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            {wbin, wptr} <= '0;
        end else begin
            {wbin, wptr} <= {wbin_next, wgray_next};
        end
    end

    assign waddr = wbin[ADDR_WIDTH-1:0];
    assign wbin_next = wbin + (winc & ~wfull);
    assign wgray_next = (wbin_next >> 1) ^ wbin_next;

    assign wfull_val = (wgray_next == {~rptr_sync[ADDR_WIDTH:ADDR_WIDTH-1], rptr_sync[ADDR_WIDTH-2:0]});

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            wfull <= 1'b0;
            almost_full <= 1'b0;
        end else begin
            wfull <= wfull_val;
            almost_full <= almost_full_val;
        end
    end

    always_comb begin
        logic [ADDR_WIDTH:0] wptr_bin, rptr_bin;
        logic [ADDR_WIDTH:0] fill_count;

        rptr_bin = gray_to_bin(rptr_sync);
        wptr_bin = wbin;

        // (ADDR_WIDTH+1)-bit unsigned subtraction wraps modulo 2*DEPTH,
        // matching the range of the extended binary pointers.
        fill_count = wptr_bin - rptr_bin;
        almost_full_val = (fill_count >= ALMOST_FULL_THRESH);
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

