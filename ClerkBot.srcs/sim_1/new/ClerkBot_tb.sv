`timescale 1ns / 1ps

module ClerkBot_tb;

    localparam logic [1:0] NOT_DONE_NOT_ASSIGNED = 2'd0;
    localparam logic [1:0] NOT_DONE_ASSIGNED     = 2'd1;
    localparam logic [1:0] IN_PROGRESS           = 2'd2;
    localparam logic [1:0] DONE_FOR_CYCLE        = 2'd3;

    localparam logic [1:0] NO_RESULT               = 2'd0;
    localparam logic [1:0] COMPLETED_FIRST_PERIOD  = 2'd1;
    localparam logic [1:0] COMPLETED_SECOND_PERIOD = 2'd2;
    localparam logic [1:0] TIMED_OUT               = 2'd3;

    localparam logic [15:0] FIRST_PERIOD_LAST_COUNT  = 16'd6;
    localparam logic [15:0] SECOND_PERIOD_LAST_COUNT = 16'd4;

    // Four chores leave one of the five roommates unassigned each week
    localparam integer TEST_CHORE_COUNT = 4;

    typedef enum logic [2:0] {
        ASSIGN_CHORE,
        START_CHORE,
        TICK,
        COMPLETE_CHORE,
        ADVANCE_WEEK,
        REJECT_CHORE,
        FINISH_INSTANTLY
    } event_t;

    logic clk;
    logic reset;
    logic [2:0] roommate_select;
    logic next_week;
    logic assign_chore;
    logic reject;
    logic instant_finish;
    logic start;
    logic chore_completed;
    logic one_second_tick;

    logic [2:0] selected_chore;
    logic [2:0] active_roommate;
    logic [2:0] active_chore;
    logic [1:0] chore_state;
    logic [7:0] score;
    logic [15:0] timer;
    logic [1:0] timing_result;

    ClerkBot #(
        .NUM_CHORES(TEST_CHORE_COUNT)
    ) dut (
        .clk(clk),
        .reset(reset),
        .roommate_select(roommate_select),
        .next_week(next_week),
        .assign_chore(assign_chore),
        .reject(reject),
        .instant_finish(instant_finish),
        .start(start),
        .chore_completed(chore_completed),
        .one_second_tick(one_second_tick),
        .selected_chore(selected_chore),
        .active_roommate(active_roommate),
        .active_chore(active_chore),
        .chore_state(chore_state),
        .score(score),
        .timer(timer),
        .timing_result(timing_result)
    );

    // 100 MHz clock; the test supplies accelerated second ticks
    always #5 clk = ~clk;

    // Drives one event and returns after the design has sampled it
    task automatic pulse(input event_t action);
        @(negedge clk);
        next_week       = (action == ADVANCE_WEEK);
        assign_chore    = (action == ASSIGN_CHORE);
        reject          = (action == REJECT_CHORE);
        instant_finish  = (action == FINISH_INSTANTLY);
        start           = (action == START_CHORE);
        chore_completed = (action == COMPLETE_CHORE);
        one_second_tick = (action == TICK);

        @(negedge clk);
        next_week       = 1'b0;
        assign_chore    = 1'b0;
        reject          = 1'b0;
        instant_finish  = 1'b0;
        start           = 1'b0;
        chore_completed = 1'b0;
        one_second_tick = 1'b0;
    endtask

    // Checks the public workflow and timer outputs
    task automatic check_outputs(
        input logic [1:0] expected_state,
        input logic [7:0] expected_score,
        input logic [15:0] expected_timer,
        input logic [1:0] expected_result
    );
        if (chore_state !== expected_state)
            $fatal(1, "Expected chore state %d, got %d",
                   expected_state, chore_state);
        if (score !== expected_score)
            $fatal(1, "Expected score %d, got %d", expected_score, score);
        if (timer !== expected_timer)
            $fatal(1, "Expected timer %d, got %d", expected_timer, timer);
        if (timing_result !== expected_result)
            $fatal(1, "Expected timing result %d, got %d",
                   expected_result, timing_result);
    endtask

    // Checks the latched assignment independently of the scheduler lookup
    task automatic check_active_assignment(
        input logic [2:0] expected_roommate,
        input logic [2:0] expected_chore
    );
        if (active_roommate !== expected_roommate ||
            active_chore !== expected_chore)
            $fatal(1, "Expected active roommate/chore %d/%d, got %d/%d",
                   expected_roommate, expected_chore,
                   active_roommate, active_chore);
    endtask

    // Checks that a roommate with no scheduled chore cannot start the timer
    task automatic check_blocked_assignment(input logic [2:0] roommate_id);
        roommate_select = roommate_id;
        pulse(ASSIGN_CHORE);
        if (selected_chore !== 3'd0)
            $fatal(1, "Expected no scheduled chore for ID %d", roommate_id);
        check_active_assignment(3'd0, 3'd0);

        pulse(START_CHORE);
        pulse(TICK);
        check_outputs(NOT_DONE_NOT_ASSIGNED, 8'd0, 16'd0, NO_RESULT);
    endtask

    // Checks that completion blocks assignment without hiding the schedule
    task automatic check_weekly_block(input logic [1:0] expected_result);
        pulse(ASSIGN_CHORE);
        if (selected_chore === 3'd0)
            $fatal(1, "Expected a scheduled chore for the completed roommate");
        check_outputs(NOT_DONE_NOT_ASSIGNED, 8'd0, 16'd0, expected_result);
        check_active_assignment(3'd0, 3'd0);
    endtask

    // Assigns a chore and checks that starting it clears the timer result
    task automatic start_assigned_chore(input logic [7:0] expected_score);
        pulse(ASSIGN_CHORE);
        if (chore_state !== NOT_DONE_ASSIGNED)
            $fatal(1, "Expected assigned state, got %d", chore_state);

        pulse(START_CHORE);
        check_outputs(IN_PROGRESS, expected_score, 16'd0, NO_RESULT);
    endtask

    // The workflow consumes the registered timing result on the next clock
    task automatic check_timed_end(
        input logic [1:0] expected_result,
        input logic [7:0] expected_score
    );
        check_outputs(IN_PROGRESS, expected_score, 16'd0, expected_result);

        @(negedge clk);
        check_outputs(DONE_FOR_CYCLE, expected_score, 16'd0, expected_result);

        @(negedge clk);
        check_outputs(NOT_DONE_NOT_ASSIGNED, expected_score, 16'd0,
                      expected_result);
        check_active_assignment(3'd0, 3'd0);
    endtask

    initial begin
        clk             = 1'b0;
        reset           = 1'b1;
        roommate_select = 3'd0;
        next_week       = 1'b0;
        assign_chore    = 1'b0;
        reject          = 1'b0;
        instant_finish  = 1'b0;
        start           = 1'b0;
        chore_completed = 1'b0;
        one_second_tick = 1'b0;

        repeat (2) @(negedge clk);
        reset = 1'b0;

        // ID 0 is invalid; roommate 5 has no chore in the first week
        check_blocked_assignment(3'd0);
        check_blocked_assignment(3'd5);

        // Week changes update the lookup, not the active assignment
        roommate_select = 3'd1;
        start_assigned_chore(8'd0);
        check_active_assignment(3'd1, 3'd1);
        pulse(ADVANCE_WEEK);
        if (selected_chore !== 3'd2)
            $fatal(1, "Expected roommate 1's new weekly chore to be 2");
        check_active_assignment(3'd1, 3'd1);

        // A different selection cannot replace the chore in progress
        roommate_select = 3'd2;
        pulse(ASSIGN_CHORE);
        if (selected_chore !== 3'd3)
            $fatal(1, "Expected roommate 2's new weekly chore to be 3");
        check_active_assignment(3'd1, 3'd1);

        // On-time completion of last week's chore leaves the new slot open
        pulse(TICK);
        check_outputs(IN_PROGRESS, 8'd0, 16'd1, NO_RESULT);
        pulse(COMPLETE_CHORE);
        check_timed_end(COMPLETED_FIRST_PERIOD, 8'd0);

        roommate_select = 3'd1;
        pulse(ASSIGN_CHORE);
        check_active_assignment(3'd1, 3'd2);
        pulse(FINISH_INSTANTLY);
        check_outputs(DONE_FOR_CYCLE, 8'd0, 16'd0, COMPLETED_FIRST_PERIOD);
        @(negedge clk);
        check_weekly_block(COMPLETED_FIRST_PERIOD);

        // Late completion fills roommate 2's slot without a penalty
        roommate_select = 3'd2;
        start_assigned_chore(8'd0);
        check_active_assignment(3'd2, 3'd3);
        repeat (FIRST_PERIOD_LAST_COUNT) pulse(TICK);
        check_outputs(IN_PROGRESS, 8'd0, FIRST_PERIOD_LAST_COUNT, NO_RESULT);
        pulse(TICK);
        check_outputs(IN_PROGRESS, 8'd0, 16'd0, NO_RESULT);
        pulse(TICK);
        check_outputs(IN_PROGRESS, 8'd0, 16'd1, NO_RESULT);
        pulse(COMPLETE_CHORE);
        check_timed_end(COMPLETED_SECOND_PERIOD, 8'd0);
        check_weekly_block(COMPLETED_SECOND_PERIOD);

        // Charge roommate 3 for timeout even while roommate 2 is selected
        roommate_select = 3'd3;
        start_assigned_chore(8'd0);
        check_active_assignment(3'd3, 3'd4);
        roommate_select = 3'd2;
        repeat (FIRST_PERIOD_LAST_COUNT + 1) pulse(TICK);
        repeat (SECOND_PERIOD_LAST_COUNT) pulse(TICK);
        check_outputs(IN_PROGRESS, 8'd0, SECOND_PERIOD_LAST_COUNT, NO_RESULT);
        pulse(TICK);
        check_timed_end(TIMED_OUT, 8'd0);

        // Timeout and rejection accumulate penalties but allow retries
        roommate_select = 3'd3;
        pulse(ASSIGN_CHORE);
        check_outputs(NOT_DONE_ASSIGNED, 8'd1, 16'd0, TIMED_OUT);
        pulse(REJECT_CHORE);
        check_outputs(NOT_DONE_NOT_ASSIGNED, 8'd2, 16'd0, TIMED_OUT);
        pulse(ASSIGN_CHORE);
        check_outputs(NOT_DONE_ASSIGNED, 8'd2, 16'd0, TIMED_OUT);
        pulse(FINISH_INSTANTLY);
        check_outputs(DONE_FOR_CYCLE, 8'd2, 16'd0, TIMED_OUT);
        @(negedge clk);

        // A new week keeps roommate 3's score and reopens roommate 2's slot
        pulse(ADVANCE_WEEK);
        check_outputs(NOT_DONE_NOT_ASSIGNED, 8'd2, 16'd0, TIMED_OUT);
        roommate_select = 3'd2;
        pulse(ASSIGN_CHORE);
        check_active_assignment(3'd2, 3'd4);
        check_outputs(NOT_DONE_ASSIGNED, 8'd0, 16'd0, TIMED_OUT);

        $display("ClerkBot_tb PASSED");
        $finish;
    end

endmodule
