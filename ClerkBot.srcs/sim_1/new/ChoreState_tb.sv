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
    logic timing_done;
    logic timing_completed;

    logic [1:0] state;
    logic assignment_accepted;
    logic assignment_active;
    logic completion_accepted;
    logic penalty_accepted;
    logic start_timing;

    localparam logic [1:0] NOT_DONE_NOT_ASSIGNED = 2'b00;
    localparam logic [1:0] NOT_DONE_ASSIGNED     = 2'b01;
    localparam logic [1:0] IN_PROGRESS           = 2'b10;
    localparam logic [1:0] DONE_FOR_CYCLE        = 2'b11;

    typedef enum logic [2:0] {
        ASSIGN_CHORE,
        REJECT_CHORE,
        FINISH_INSTANTLY,
        START_CHORE,
        COMPLETE_TIMED_CHORE,
        TIME_OUT_CHORE
    } event_t;

    ChoreState dut (
        .clk(clk),
        .reset(reset),
        .assign_chore(assign_chore),
        .reject(reject),
        .instant_finish(instant_finish),
        .start(start),
        .timing_done(timing_done),
        .timing_completed(timing_completed),
        .state(state),
        .assignment_accepted(assignment_accepted),
        .assignment_active(assignment_active),
        .completion_accepted(completion_accepted),
        .penalty_accepted(penalty_accepted),
        .start_timing(start_timing)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // Drives one event between falling edges to avoid a rising-edge race
    task automatic send_event(input event_t action);
        logic expected_assignment;
        logic expected_start;
        logic expected_completion;
        logic expected_penalty;

        @(negedge clk);
        expected_assignment = (action == ASSIGN_CHORE) &&
                              (state == NOT_DONE_NOT_ASSIGNED);
        expected_start = (action == START_CHORE) &&
                         (state == NOT_DONE_ASSIGNED);
        expected_completion =
            ((action == FINISH_INSTANTLY) && (state == NOT_DONE_ASSIGNED)) ||
            ((action == COMPLETE_TIMED_CHORE) && (state == IN_PROGRESS));
        expected_penalty =
            ((action == REJECT_CHORE) && (state == NOT_DONE_ASSIGNED)) ||
            ((action == TIME_OUT_CHORE) && (state == IN_PROGRESS));
        assign_chore     = (action == ASSIGN_CHORE);
        reject           = (action == REJECT_CHORE);
        instant_finish   = (action == FINISH_INSTANTLY);
        start            = (action == START_CHORE);
        timing_done      = (action == COMPLETE_TIMED_CHORE) ||
                           (action == TIME_OUT_CHORE);
        timing_completed = (action == COMPLETE_TIMED_CHORE);

        // Allow the combinational handshakes to settle before checking them
        #1;
        if (assignment_accepted !== expected_assignment)
            $fatal(1, "Expected assignment_accepted %b, got %b",
                   expected_assignment, assignment_accepted);
        if (start_timing !== expected_start)
            $fatal(1, "Expected start_timing %b, got %b",
                   expected_start, start_timing);
        if (completion_accepted !== expected_completion)
            $fatal(1, "Expected completion_accepted %b, got %b",
                   expected_completion, completion_accepted);
        if (penalty_accepted !== expected_penalty)
            $fatal(1, "Expected penalty_accepted %b, got %b",
                   expected_penalty, penalty_accepted);

        @(negedge clk);
        if (assignment_accepted !== 1'b0)
            $fatal(1, "assignment_accepted stayed high after assignment");
        if (start_timing !== 1'b0)
            $fatal(1, "start_timing stayed high after the start edge");
        if (completion_accepted !== 1'b0 || penalty_accepted !== 1'b0)
            $fatal(1, "An outcome stayed high after its transition");
        assign_chore     = 1'b0;
        reject           = 1'b0;
        instant_finish   = 1'b0;
        start            = 1'b0;
        timing_done      = 1'b0;
        timing_completed = 1'b0;
    endtask

    // Fails on unexpected state or assignment status
    task automatic check_state(input logic [1:0] expected_state);
        if (state !== expected_state)
            $fatal(1, "Expected state %b, got %b", expected_state, state);
        if (assignment_active !== (expected_state != NOT_DONE_NOT_ASSIGNED))
            $fatal(1, "Unexpected assignment_active in state %b", state);
    endtask

    initial begin
        clk              = 1'b0;
        reset            = 1'b1;
        assign_chore     = 1'b0;
        reject           = 1'b0;
        instant_finish   = 1'b0;
        start            = 1'b0;
        timing_done      = 1'b0;
        timing_completed = 1'b0;

        repeat (2) @(negedge clk);
        reset = 1'b0;
        check_state(NOT_DONE_NOT_ASSIGNED);

        // An unassigned chore cannot start or incur a rejection penalty
        send_event(START_CHORE);
        check_state(NOT_DONE_NOT_ASSIGNED);
        send_event(REJECT_CHORE);
        check_state(NOT_DONE_NOT_ASSIGNED);

        send_event(ASSIGN_CHORE);
        check_state(NOT_DONE_ASSIGNED);
        send_event(REJECT_CHORE);
        check_state(NOT_DONE_NOT_ASSIGNED);

        send_event(ASSIGN_CHORE);
        check_state(NOT_DONE_ASSIGNED);
        send_event(FINISH_INSTANTLY);
        check_state(DONE_FOR_CYCLE);

        @(negedge clk);
        check_state(NOT_DONE_NOT_ASSIGNED);

        send_event(ASSIGN_CHORE);
        send_event(START_CHORE);
        check_state(IN_PROGRESS);
        send_event(COMPLETE_TIMED_CHORE);
        check_state(DONE_FOR_CYCLE);

        @(negedge clk);
        check_state(NOT_DONE_NOT_ASSIGNED);

        // Timeout ends the chore but reports a penalty instead of completion
        send_event(ASSIGN_CHORE);
        send_event(START_CHORE);
        check_state(IN_PROGRESS);
        send_event(TIME_OUT_CHORE);
        check_state(DONE_FOR_CYCLE);

        @(negedge clk);
        check_state(NOT_DONE_NOT_ASSIGNED);
        $display("ChoreState_tb PASSED");
        $finish;
    end

endmodule
