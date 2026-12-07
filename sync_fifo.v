// 8-bit Synchronous FIFO (single clock domain)
// Parameterised width/depth, full/empty flags, occupancy count,
// and sticky-per-cycle overflow/underflow error flags.
module sync_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH      = 16,                 // must be a power of 2
    parameter ADDR_WIDTH = $clog2(DEPTH)
)(
    input  wire                  clk,
    input  wire                  rst_n,        // active-low synchronous reset
    input  wire                  push,
    input  wire                  pop,
    input  wire [DATA_WIDTH-1:0] din,
    output reg  [DATA_WIDTH-1:0] dout,
    output wire                  full,
    output wire                  empty,
    output wire [ADDR_WIDTH:0]   count,
    output reg                   overflow,     // push attempted while full
    output reg                   underflow     // pop attempted while empty
);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg [ADDR_WIDTH:0]   wptr, rptr;           // extra MSB distinguishes full/empty

    assign empty = (wptr == rptr);
    assign full  = (wptr[ADDR_WIDTH]     != rptr[ADDR_WIDTH]) &&
                   (wptr[ADDR_WIDTH-1:0] == rptr[ADDR_WIDTH-1:0]);
    assign count = wptr - rptr;

    wire do_push = push && !full;
    wire do_pop  = pop  && !empty;

    always @(posedge clk) begin
        if (!rst_n) begin
            wptr      <= 0;
            rptr      <= 0;
            dout      <= 0;
            overflow  <= 1'b0;
            underflow <= 1'b0;
        end else begin
            overflow  <= push && full;
            underflow <= pop  && empty;

            if (do_push) begin
                mem[wptr[ADDR_WIDTH-1:0]] <= din;
                wptr <= wptr + 1'b1;
            end
            if (do_pop) begin
                dout <= mem[rptr[ADDR_WIDTH-1:0]];
                rptr <= rptr + 1'b1;
            end
        end
    end
endmodule
