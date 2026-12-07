`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 03:45:55 PM
// Design Name: 
// Module Name: ChoreState_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module ChoreState_tb;

    logic clk;
    logic reset;
    logic assign_chore;
    logic reject;
    logic instant_finish;
    logic start;
    logic chore_completed;

    logic [1:0]  state;
    logic [7:0]  score;
    logic [15:0] timer;

    localparam logic [1:0] NOT_DONE_NOT_ASSIGNED = 2'b00;
    localparam logic [1:0] NOT_DONE_ASSIGNED     = 2'b01;
    localparam logic [1:0] IN_PROGRESS           = 2'b10;
    localparam logic [1:0] DONE_FOR_CYCLE        = 2'b11;

ChoreState dut (
    .clk             (clk),
    .reset           (reset),
    .assign_chore    (assign_chore),
    .reject          (reject),
    .instant_finish  (instant_finish),
    .start           (start),
    .chore_completed (chore_completed),
    .state           (state),
    .score           (score),
    .timer           (timer)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // Sends one input event for one clock cycle
    task automatic send_event(
        input logic assign_value,
        input logic reject_value,
        input logic instant_finish_value,
        input logic start_value,
        input logic chore_completed_value
    );
        begin
           assign_chore     = assign_value;
            reject          = reject_value;
            instant_finish  = instant_finish_value;
            start           = start_value;
            chore_completed = chore_completed_value;

            @(posedge clk);
            #1;

            assign_chore          = 1'b0;
            reject          = 1'b0;
            instant_finish  = 1'b0;
            start           = 1'b0;
            chore_completed = 1'b0;
        end
    endtask

    // Stops only if an expected state or score is wrong
    task automatic check_values(
        input logic [1:0] expected_state,
        input logic [7:0] expected_score
    );
        begin
            if (state != expected_state || score != expected_score) begin
                $fatal(1, "Expected state = %b, score = %0d; got state = %b, score = %0d",
                       expected_state, expected_score, state, score);
            end
        end
    endtask

    initial begin
        clk             = 1'b0;
        reset           = 1'b1;
        assign_chore    = 1'b0;
        reject          = 1'b0;
        instant_finish  = 1'b0;
        start           = 1'b0;
        chore_completed = 1'b0;

        // Reset
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;
        check_values(NOT_DONE_NOT_ASSIGNED, 8'd0);

        // Assign chore
        send_event(1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
        check_values(NOT_DONE_ASSIGNED, 8'd0);

        // Reject chore: score becomes 1
        send_event(1'b0, 1'b1, 1'b0, 1'b0, 1'b0);
        check_values(NOT_DONE_NOT_ASSIGNED, 8'd1);

        // Assign, then instant finish: score becomes 2
        send_event(1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
        check_values(NOT_DONE_ASSIGNED, 8'd1);

        send_event(1'b0, 1'b0, 1'b1, 1'b0, 1'b0);
        check_values(DONE_FOR_CYCLE, 8'd2);

        // Done state returns to initial state
        @(posedge clk);
        #1;
        check_values(NOT_DONE_NOT_ASSIGNED, 8'd2);

        // Assign and start chore
        send_event(1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
        send_event(1'b0, 1'b0, 1'b0, 1'b1, 1'b0);
        check_values(IN_PROGRESS, 8'd2);

        // Timer visibly increments in waveform
        repeat (2) @(posedge clk);

        // Complete chore: score becomes 3
        send_event(1'b0, 1'b0, 1'b0, 1'b0, 1'b1);
        check_values(DONE_FOR_CYCLE, 8'd3);

        #10;
        $finish;
    end

endmodule
