`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 01:14:35 PM
// Design Name: 
// Module Name: VisitorStatus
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


module VisitorStatus (
    input  logic clk,
    input  logic reset,

    input  logic visitor_mode,
    input  logic [2:0] roommate_select,
    input  logic guest_present,
    input  logic confirm,

    output logic [1:0] state,
    output logic [2:0] selected_roommate,
    output logic [4:0] guest_status,
    output logic status_saved
);

    typedef enum logic [1:0] {
        VISITOR_IDLE,
        SELECT_ROOMMATE,
        SET_GUEST_STATUS,
        STATUS_SAVED
    } state_t;

    state_t current_state, next_state;

    localparam logic [2:0] FIRST_ROOMMATE_ID = 3'd1;
    localparam logic [2:0] LAST_ROOMMATE_ID  = 3'd5;
    logic valid_roommate;

    // Only the five assigned roommate IDs can advance past selection
    assign valid_roommate = (roommate_select >= FIRST_ROOMMATE_ID) &&
                            (roommate_select <= LAST_ROOMMATE_ID);

    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            current_state <= VISITOR_IDLE;
        else
            current_state <= next_state;
    end

    always_comb begin
        next_state = current_state;

        case (current_state)

            VISITOR_IDLE:
                if (visitor_mode)
                    next_state = SELECT_ROOMMATE;

            SELECT_ROOMMATE:
                if (!visitor_mode)
                    next_state = VISITOR_IDLE;
                else if (confirm && valid_roommate)
                    next_state = SET_GUEST_STATUS;

            SET_GUEST_STATUS:
                if (!visitor_mode)
                    next_state = VISITOR_IDLE;
                else if (confirm)
                    next_state = STATUS_SAVED;

            STATUS_SAVED:
                if (!visitor_mode)
                    next_state = VISITOR_IDLE;
                else
                    next_state = SELECT_ROOMMATE;

            default:
                next_state = VISITOR_IDLE;

        endcase
    end

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            selected_roommate <= 0;
            guest_status <= 0;
        end

        else begin
            // Latch the selection only when the state machine accepts it
            if (current_state == SELECT_ROOMMATE &&
                next_state == SET_GUEST_STATUS)
                selected_roommate <= roommate_select;

            // Write only on the save transition so leaving visitor mode wins
            if (current_state == SET_GUEST_STATUS &&
                next_state == STATUS_SAVED) begin
                case (selected_roommate)

                    1:
                        guest_status[0] <= guest_present;

                    2:
                        guest_status[1] <= guest_present;

                    3:
                        guest_status[2] <= guest_present;

                    4:
                        guest_status[3] <= guest_present;

                    5:
                        guest_status[4] <= guest_present;

                    default:
                        guest_status <= guest_status;

                endcase
            end
        end
    end

    assign state = current_state;

    assign status_saved =
        (current_state == STATUS_SAVED);

endmodule