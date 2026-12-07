`timescale 1ns / 1ps

// Schedules chores for five roommates and runs one chore at a time
module ClerkBot #(
    parameter integer NUM_CHORES = 5
) (
    input  logic clk,
    input  logic reset,

    input  logic [2:0] roommate_select,
    input  logic next_week, // One clock pulse from the caller
    input  logic assign_chore,
    input  logic reject,
    input  logic instant_finish,
    input  logic start,
    input  logic chore_completed,
    input  logic one_second_tick,

    output logic [2:0] selected_chore,
    output logic [7:1] pending_chores, // Bit n is set while chore n is due
    output logic [2:0] active_roommate,
    output logic [2:0] active_chore,
    output logic [1:0] chore_state,
    output logic [7:0] score, // Selected roommate's penalty total
    output logic [15:0] timer,
    output logic [1:0] timing_result
);

    localparam logic [1:0] COMPLETED_FIRST_PERIOD  = 2'd1;
    localparam logic [1:0] COMPLETED_SECOND_PERIOD = 2'd2;
    localparam logic [2:0] FIRST_ROOMMATE_ID = 3'd1;
    localparam logic [2:0] LAST_ROOMMATE_ID  = 3'd5;
    localparam logic [2:0] NO_ROOMMATE      = 3'd0;
    localparam logic [2:0] NO_CHORE         = 3'd0;
    localparam logic [7:0] MAX_PENALTY      = '1;

    logic [2:0] weekly_chore [FIRST_ROOMMATE_ID:LAST_ROOMMATE_ID];
    logic [7:0] roommate_penalty [FIRST_ROOMMATE_ID:LAST_ROOMMATE_ID];
    logic [LAST_ROOMMATE_ID:FIRST_ROOMMATE_ID] completed_this_week;
    logic selected_completed;
    logic assignment_is_current_week;

    logic [2:0] assigned_roommate;
    logic [2:0] assigned_chore;
    logic assignment_accepted;
    logic assignment_active;
    logic completion_accepted;
    logic penalty_accepted;

    logic start_timing;
    logic timing_done;
    logic timing_completed;

    // Keep the weekly schedule independent from the active chore
    chore_selection #(
        .NUM_CHORES(NUM_CHORES)
    ) weekly_schedule (
        .clk(clk),
        .reset(reset),
        .next_week(next_week),
        .person1_chore(weekly_chore[1]),
        .person2_chore(weekly_chore[2]),
        .person3_chore(weekly_chore[3]),
        .person4_chore(weekly_chore[4]),
        .person5_chore(weekly_chore[5])
    );

    // Look up the schedule, penalty total, and completion for a valid ID
    always_comb begin
        selected_chore = NO_CHORE;
        score = '0;
        selected_completed = 1'b0;
        if ((roommate_select >= FIRST_ROOMMATE_ID) &&
            (roommate_select <= LAST_ROOMMATE_ID)) begin
            selected_chore = weekly_chore[roommate_select];
            score = roommate_penalty[roommate_select];
            selected_completed = completed_this_week[roommate_select];
        end
    end

    // Only mark scheduled chores whose roommates have not finished them
    always_comb begin
        pending_chores = '0;
        for (int id = FIRST_ROOMMATE_ID; id <= LAST_ROOMMATE_ID; id++) begin
            if ((weekly_chore[id] != NO_CHORE) && !completed_this_week[id])
                pending_chores[weekly_chore[id]] = 1'b1;
        end
    end

    // Capture the IDs before any same-edge schedule update takes effect
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            assigned_roommate <= NO_ROOMMATE;
            assigned_chore <= NO_CHORE;
        end
        else if (assignment_accepted) begin
            assigned_roommate <= roommate_select;
            assigned_chore <= selected_chore;
        end
    end

    // An assignment carried across a week boundary cannot fill the new slot
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            completed_this_week <= '0;
            assignment_is_current_week <= 1'b0;
        end
        else if (next_week) begin
            completed_this_week <= '0;
            assignment_is_current_week <= 1'b0;
        end
        else begin
            if (assignment_accepted)
                assignment_is_current_week <= 1'b1;
            if (completion_accepted && assignment_is_current_week)
                completed_this_week[assigned_roommate] <= 1'b1;
        end
    end

    // Charge the saved roommate and cap the total so it cannot wrap to zero
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            for (int id = FIRST_ROOMMATE_ID; id <= LAST_ROOMMATE_ID; id++)
                roommate_penalty[id] <= '0;
        end
        else if (penalty_accepted &&
                 (roommate_penalty[assigned_roommate] != MAX_PENALTY)) begin
            roommate_penalty[assigned_roommate] <=
                roommate_penalty[assigned_roommate] + 8'd1;
        end
    end

    // Show the latched IDs only while the workflow has an assignment
    assign active_roommate = assignment_active ? assigned_roommate :
                                                 NO_ROOMMATE;
    assign active_chore = assignment_active ? assigned_chore : NO_CHORE;

    // Decode the timing result so the workflow only sees success or timeout
    assign timing_completed = (timing_result == COMPLETED_FIRST_PERIOD) ||
                              (timing_result == COMPLETED_SECOND_PERIOD);

    ChoreState chore_workflow (
        .clk(clk),
        .reset(reset),
        .assign_chore(assign_chore && !selected_completed &&
                      (selected_chore != NO_CHORE)),
        .reject(reject),
        .instant_finish(instant_finish),
        .start(start),
        .timing_done(timing_done),
        .timing_completed(timing_completed),
        .state(chore_state),
        .assignment_accepted(assignment_accepted),
        .assignment_active(assignment_active),
        .completion_accepted(completion_accepted),
        .penalty_accepted(penalty_accepted),
        .start_timing(start_timing)
    );

    // Export seconds within the current period, not total elapsed seconds
    ChoreTiming chore_timer (
        .clk(clk),
        .reset(reset),
        .start(start_timing),
        .chore_completed(chore_completed),
        .one_second_tick(one_second_tick),
        .state(),
        .result(timing_result),
        .timer(timer),
        .done_for_cycle(timing_done)
    );

endmodule
