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

    task press_confirm;
        begin
            @(negedge clk);
            confirm = 1;

            @(negedge clk);
            confirm = 0;
        end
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
        visitor_mode = 1;

        @(posedge clk);

        roommate_select = 2;
        press_confirm();

        guest_present = 1;
        press_confirm();

        if (guest_status == 5'b00010)
            $display("Test 1 PASSED: Roommate 2 has a guest");
        else
            $display("Test 1 FAILED: guest_status = %b", guest_status);

        @(posedge clk);

        roommate_select = 4;
        press_confirm();

        guest_present = 1;
        press_confirm();

        if (guest_status == 5'b01010)
            $display("Test 2 PASSED: Roommates 2 and 4 have guests");
        else
            $display("Test 2 FAILED: guest_status = %b", guest_status);

        @(posedge clk);

        roommate_select = 2;
        press_confirm();

        guest_present = 0;
        press_confirm();

        if (guest_status == 5'b01000)
            $display("Test 3 PASSED: Only roommate 4 has a guest");
        else
            $display("Test 3 FAILED: guest_status = %b", guest_status);

        @(posedge clk);

        @(negedge clk);
        visitor_mode = 0;

        @(posedge clk);

        if (state == 0)
            $display("Test 4 PASSED: Returned to Visitor Idle");
        else
            $display("Test 4 FAILED: state = %d", state);

        #10;
        $finish;
    end

endmodule
