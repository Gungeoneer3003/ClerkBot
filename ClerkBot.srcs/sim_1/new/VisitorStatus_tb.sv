`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 01:16:03 PM
// Design Name: 
// Module Name: VisitorStatus_tb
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


`timescale 1ns / 1ps

module VisitorStatus_tb;

    logic clk;
    logic reset;
    logic visitor_mode;
    logic [2:0] roommate_select;
    logic guest_present;
    logic confirm;

    logic [1:0] state;
    logic [2:0] selected_roommate;
    logic [4:0] guest_status;
    logic status_saved;

    localparam logic [1:0] VISITOR_IDLE      = 2'd0;
    localparam logic [1:0] SELECT_ROOMMATE   = 2'd1;
    localparam logic [1:0] SET_GUEST_STATUS = 2'd2;
    localparam logic [1:0] STATUS_SAVED     = 2'd3;

    VisitorStatus uut (
        .clk(clk),
        .reset(reset),
        .visitor_mode(visitor_mode),
        .roommate_select(roommate_select),
        .guest_present(guest_present),
        .confirm(confirm),
        .state(state),
        .selected_roommate(selected_roommate),
        .guest_status(guest_status),
        .status_saved(status_saved)
    );

    always begin
        #5 clk = ~clk;
    end

    // Sends a one-clock confirm and returns after the registers have updated
    task automatic press_confirm;
        @(negedge clk);
        confirm = 1'b1;

        @(negedge clk);
        confirm = 1'b0;
    endtask

    // Fails on incorrect or unknown state and save outputs
    task automatic check_outputs(
        input logic [1:0] expected_state,
        input logic [4:0] expected_guests,
        input logic expected_saved
    );
        if (state !== expected_state)
            $fatal(1, "Expected state %d, got %d", expected_state, state);
        if (guest_status !== expected_guests)
            $fatal(1, "Expected guests %b, got %b",
                   expected_guests, guest_status);
        if (status_saved !== expected_saved)
            $fatal(1, "Expected status_saved %b, got %b",
                   expected_saved, status_saved);
    endtask

    // Checks the selection, guest update, and one-clock save pulse
    task automatic save_guest_status(
        input logic [2:0] roommate_id,
        input logic has_guest,
        input logic [4:0] previous_guests,
        input logic [4:0] expected_guests
    );
        roommate_select = roommate_id;
        press_confirm();
        check_outputs(SET_GUEST_STATUS, previous_guests, 1'b0);
        if (selected_roommate !== roommate_id)
            $fatal(1, "Expected roommate %d, got %d",
                   roommate_id, selected_roommate);

        guest_present = has_guest;
        press_confirm();
        check_outputs(STATUS_SAVED, expected_guests, 1'b1);

        @(negedge clk);
        check_outputs(SELECT_ROOMMATE, expected_guests, 1'b0);
    endtask

    // Checks that an invalid ID leaves the selection and guest bits intact
    task automatic reject_roommate(input logic [2:0] invalid_id);
        logic [2:0] previous_roommate;
        logic [4:0] previous_guests;

        previous_roommate = selected_roommate;
        previous_guests = guest_status;
        roommate_select = invalid_id;
        press_confirm();
        check_outputs(SELECT_ROOMMATE, previous_guests, 1'b0);
        if (selected_roommate !== previous_roommate)
            $fatal(1, "Invalid roommate ID %d changed selection", invalid_id);
    endtask

    initial begin
        clk = 0;
        reset = 1;
        visitor_mode = 0;
        roommate_select = 0;
        guest_present = 0;
        confirm = 0;

        repeat (2) @(negedge clk);
        reset = 0;

        @(negedge clk);
        check_outputs(VISITOR_IDLE, 5'b00000, 1'b0);
        visitor_mode = 1'b1;

        @(negedge clk);
        check_outputs(SELECT_ROOMMATE, 5'b00000, 1'b0);

        // Set roommate 2 and 4's guest bits, then clear just roommate 2's
        save_guest_status(3'd2, 1'b1, 5'b00000, 5'b00010);
        save_guest_status(3'd4, 1'b1, 5'b00010, 5'b01010);
        save_guest_status(3'd2, 1'b0, 5'b01010, 5'b01000);

        // All unused ID encodings must leave the FSM in selection
        reject_roommate(3'd0);
        reject_roommate(3'd6);
        reject_roommate(3'd7);

        // Try to clear roommate 4's guest bit while leaving visitor mode
        roommate_select = 3'd4;
        press_confirm();
        check_outputs(SET_GUEST_STATUS, 5'b01000, 1'b0);

        @(negedge clk);
        guest_present = 1'b0;
        visitor_mode = 1'b0;
        confirm = 1'b1;

        @(negedge clk);
        confirm = 1'b0;
        check_outputs(VISITOR_IDLE, 5'b01000, 1'b0);

        $display("VisitorStatus_tb PASSED");
        $finish;
    end

endmodule
