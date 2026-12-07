`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 03:42:01 PM
// Design Name: 
// Module Name: ChoreState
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


module ChoreState (
    input  logic clk,
    input  logic reset,

    input  logic assign_chore,
    input  logic reject,
    input  logic instant_finish,
    input  logic start,
    input  logic timing_done,
    input  logic timing_completed,

    output logic [1:0] state,
    output logic assignment_accepted,
    output logic assignment_active,
    output logic completion_accepted,
    output logic penalty_accepted,
    output logic start_timing
);

    typedef enum logic [1:0] {
        NOT_DONE_NOT_ASSIGNED,
        NOT_DONE_ASSIGNED,
        IN_PROGRESS,
        DONE_FOR_CYCLE
    } state_t;

    state_t current_state, next_state;
    logic finishing_timed_chore;

    // State register
    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            current_state <= NOT_DONE_NOT_ASSIGNED;
        else
            current_state <= next_state;
    end

    // Next-state logic
    always_comb begin
        next_state = current_state;

        case (current_state)
            NOT_DONE_NOT_ASSIGNED:
                if (assign_chore)
                    next_state = NOT_DONE_ASSIGNED;

            NOT_DONE_ASSIGNED:
                if (reject)
                    next_state = NOT_DONE_NOT_ASSIGNED;
                else if (instant_finish)
                    next_state = DONE_FOR_CYCLE;
                else if (start)
                    next_state = IN_PROGRESS;

            IN_PROGRESS:
                if (timing_done)
                    next_state = DONE_FOR_CYCLE;

            DONE_FOR_CYCLE:
                next_state = NOT_DONE_NOT_ASSIGNED;

            default:
                next_state = NOT_DONE_NOT_ASSIGNED;
        endcase
    end

    // Report outcomes on the same edge that commits the state transition
    assign finishing_timed_chore = (current_state == IN_PROGRESS) &&
                                  (next_state == DONE_FOR_CYCLE);

    // Instant finish and either successful timed finish count as completion
    assign completion_accepted = !reset &&
        (((current_state == NOT_DONE_ASSIGNED) &&
          (next_state == DONE_FOR_CYCLE)) ||
         (finishing_timed_chore && timing_completed));

    // Only rejecting an assignment or running out of time incurs a penalty
    assign penalty_accepted = !reset &&
        (((current_state == NOT_DONE_ASSIGNED) &&
          (next_state == NOT_DONE_NOT_ASSIGNED)) ||
         (finishing_timed_chore && !timing_completed));

    // The top latches its selected IDs on the edge that assigns the chore
    assign assignment_accepted = !reset &&
                                 (current_state == NOT_DONE_NOT_ASSIGNED) &&
                                 (next_state == NOT_DONE_ASSIGNED);

    // Keep the assigned IDs visible through the done state
    assign assignment_active = (current_state != NOT_DONE_NOT_ASSIGNED);

    // Start the timer on the same clock edge that accepts the chore start
    assign start_timing = !reset && (current_state == NOT_DONE_ASSIGNED) &&
                          (next_state == IN_PROGRESS);
    assign state = current_state;

endmodule
