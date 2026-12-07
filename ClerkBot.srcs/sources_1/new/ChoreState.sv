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
    input  logic chore_completed,

    output logic [1:0] state,
    output logic [7:0] score,
    output logic [15:0] timer
);

    typedef enum logic [1:0] {
        NOT_DONE_NOT_ASSIGNED,
        NOT_DONE_ASSIGNED,
        IN_PROGRESS,
        DONE_FOR_CYCLE
    } state_t;

    state_t current_state, next_state;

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
                if (chore_completed)
                    next_state = DONE_FOR_CYCLE;
                // Add timer-expired condition here later

            DONE_FOR_CYCLE:
                next_state = NOT_DONE_NOT_ASSIGNED;

            default:
                next_state = NOT_DONE_NOT_ASSIGNED;
        endcase
    end

    // Score and timer
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            score <= 0;
            timer <= 0;
        end
        else begin
            // Timer only runs while the chore is active
            if (current_state == IN_PROGRESS)
                timer <= timer + 1;
            else
                timer <= 0;

            // Score changes only on the event transitions
            if (current_state == NOT_DONE_ASSIGNED && reject)
                score <= score + 1;
            else if (current_state == NOT_DONE_ASSIGNED && instant_finish)
                score <= score + 1;
            else if (current_state == IN_PROGRESS && chore_completed)
                score <= score + 1;
        end
    end

    assign state = current_state;

endmodule
