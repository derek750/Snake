// connect the keyboard, game, and VGA display on the DE1-SoC
module snake_top (
    input wire CLOCK_50,
    input wire [3:0] KEY,
    input wire PS2_CLK,
    input wire PS2_DAT,
    input wire [8:0] SW,
    output wire [6:0] HEX0,
    output wire [6:0] HEX1,
    output wire [6:0] HEX2,
    output wire [7:0] VGA_R,
    output wire [7:0] VGA_G,
    output wire [7:0] VGA_B,
    output wire VGA_HS,
    output wire VGA_VS,
    output wire VGA_BLANK_N,
    output wire VGA_SYNC_N,
    output wire VGA_CLK
);
    wire reset = !KEY[0];
    wire paused;
    wire [1:0] movement_direction;
    wire [1:0] current_direction;
    wire [7:0] length;
    wire [7:0] read_index;
    wire [3:0] read_x;
    wire [4:0] read_y;
    wire [3:0] food_x;
    wire [4:0] food_y;
    wire food_ready;
    wire food_eaten;
    wire [7:0] score;
    wire [3:0] ones;
    wire [3:0] tens;
    wire [3:0] hundreds;
    wire [7:0] vga_x;
    wire [6:0] vga_y;
    wire [8:0] vga_color;
    wire plot;

    ps2_keyboard keyboard (
        .clk(CLOCK_50),
        .reset(reset),
        .ps2_clk(PS2_CLK),
        .ps2_dat(PS2_DAT),
        .current_direction(current_direction),
        .movement_direction(movement_direction),
        .paused(paused)
    );

    game snake (
        .paused(paused),
        .clk(CLOCK_50),
        .reset(reset),
        .SW(SW),
        .movement_direction(movement_direction),
        .read_index(read_index),
        .read_x(read_x),
        .read_y(read_y),
        .length(length),
        .current_direction(current_direction),
        .food_x(food_x),
        .food_y(food_y),
        .food_ready(food_ready),
        .food_eaten(food_eaten)
    );

    score_counter counter (
        .clk(CLOCK_50), .reset(reset), .food_eaten(food_eaten), .score(score)
    );

    assign ones = score % 8'd10;
    assign tens = (score / 8'd10) % 8'd10;
    assign hundreds = score / 8'd100;

    seven_seg_decoder ones_display (.digit(ones), .segments(HEX0));
    seven_seg_decoder tens_display (.digit(tens), .segments(HEX1));
    seven_seg_decoder hundreds_display (.digit(hundreds), .segments(HEX2));

    snake_renderer renderer (
        .clk(CLOCK_50),
        .reset(reset),
        .length(length),
        .read_index(read_index),
        .segment_x(read_x),
        .segment_y(read_y),
        .food_x(food_x),
        .food_y(food_y),
        .food_ready(food_ready),
        .vga_x(vga_x),
        .vga_y(vga_y),
        .vga_color(vga_color),
        .plot(plot)
    );

    vga_adapter VGA (
        .resetn(KEY[1]), // separate active-low VGA reset
        .clock(CLOCK_50),
        .color(vga_color),
        .x(vga_x),
        .y(vga_y),
        .write(plot),
        .VGA_R(VGA_R),
        .VGA_G(VGA_G),
        .VGA_B(VGA_B),
        .VGA_HS(VGA_HS),
        .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N),
        .VGA_SYNC_N(VGA_SYNC_N),
        .VGA_CLK(VGA_CLK)
    );
    defparam VGA.RESOLUTION = "160x120";
    defparam VGA.COLOR_DEPTH = 9;
    defparam VGA.BACKGROUND_IMAGE = "UNUSED";
endmodule
