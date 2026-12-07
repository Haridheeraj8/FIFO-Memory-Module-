`timescale 1ns/1ps
// Self-checking testbench: reset, fill, overflow, drain, underflow,
// simultaneous push/pop, and a randomized stress test against a reference model.
module sync_fifo_tb;
    localparam DW = 8, DEPTH = 16, AW = 4;

    reg clk = 0, rst_n = 0, push = 0, pop = 0;
    reg  [DW-1:0] din = 0;
    wire [DW-1:0] dout;
    wire full, empty, overflow, underflow;
    wire [AW:0] count;

    sync_fifo #(DW, DEPTH) dut (.clk(clk), .rst_n(rst_n), .push(push), .pop(pop),
        .din(din), .dout(dout), .full(full), .empty(empty), .count(count),
        .overflow(overflow), .underflow(underflow));

    always #5 clk = ~clk;

    // Reference model
    reg [DW-1:0] model [0:4095];
    integer m_wr = 0, m_rd = 0, errors = 0, checks = 0;
    reg exp_valid = 0; reg [DW-1:0] exp_data;

    // Sample on posedge (DUT outputs still hold pre-edge values here)
    always @(posedge clk) if (rst_n) begin
        exp_valid <= 0;
        if (pop && !empty) begin
            exp_valid <= 1;
            exp_data  <= model[m_rd % 4096];
            m_rd = m_rd + 1;
        end
        if (push && !full) begin
            model[m_wr % 4096] = din;
            m_wr = m_wr + 1;
        end
    end

    // Check after the edge
    always @(negedge clk) if (rst_n) begin
        if (exp_valid) begin
            checks = checks + 1;
            if (dout !== exp_data) begin
                errors = errors + 1;
                $display("[%0t] MISMATCH dout=%h expected=%h", $time, dout, exp_data);
            end
        end
        if (count !== (m_wr - m_rd)) begin
            errors = errors + 1;
            $display("[%0t] COUNT MISMATCH dut=%0d model=%0d", $time, count, m_wr - m_rd);
        end
    end

    task cycle(input p, input q, input [DW-1:0] d);
        begin
            @(negedge clk); push = p; pop = q; din = d;
        end
    endtask

    task expect_flag(input cond, input [255:0] name);
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    integer i;
    initial begin
        $dumpfile("sync_fifo.vcd");
        $dumpvars(0, sync_fifo_tb);

        // 1. Reset
        repeat (3) @(negedge clk);
        rst_n = 1;
        @(negedge clk);
        expect_flag(empty && !full && count == 0, "empty after reset");

        // 2. Fill completely
        for (i = 0; i < DEPTH; i = i + 1) cycle(1, 0, i + 8'hA0);
        cycle(0, 0, 0); @(negedge clk);
        expect_flag(full && !empty && count == DEPTH, "full after DEPTH pushes");

        // 3. Overflow attempt (data must be dropped)
        cycle(1, 0, 8'hFF); cycle(0, 0, 0); @(negedge clk);
        expect_flag(count == DEPTH, "overflow push ignored");

        // 4. Drain completely
        for (i = 0; i < DEPTH; i = i + 1) cycle(0, 1, 0);
        cycle(0, 0, 0); @(negedge clk);
        expect_flag(empty && count == 0, "empty after DEPTH pops");

        // 5. Underflow attempt
        cycle(0, 1, 0); cycle(0, 0, 0); @(negedge clk);
        expect_flag(empty && count == 0, "underflow pop ignored");

        // 6. Simultaneous push/pop (preload 4 entries first)
        for (i = 0; i < 4; i = i + 1) cycle(1, 0, i + 8'h10);
        for (i = 0; i < 20; i = i + 1) cycle(1, 1, i + 8'h40);
        cycle(0, 0, 0); @(negedge clk);
        expect_flag(count == 4, "count stable under simultaneous push/pop");
        for (i = 0; i < 4; i = i + 1) cycle(0, 1, 0);
        cycle(0, 0, 0);

        // 7. Randomized stress
        for (i = 0; i < 3000; i = i + 1) cycle($random, $random, $random);
        cycle(0, 0, 0);
        repeat (5) @(negedge clk);

        $display("----------------------------------------");
        $display("Data checks: %0d   Errors: %0d", checks, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("TESTS FAILED");
        $finish;
    end
endmodule
