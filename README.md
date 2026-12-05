# FPGA Snake

**The classic Snake game, built entirely in Verilog on a DE1-SoC FPGA.**

Steer with a PS/2 keyboard, collect food, and grow across a VGA display. The snake advances one cell every **0.2 seconds**, with each food item adding one segment and one point to the board's seven-segment score display.

Counters, coordinate registers, and state machines implement the game directly in digital hardware.

Built for **ECE241 (Digital Systems)** at the **University of Toronto**.

<p align="center">
  <img src="docs/images/snake-demo.png" alt="Snake running on a VGA monitor, showing the green checkerboard, blue head, red body, and brown food" width="760">
</p>

---

## Features

| Feature | What it does |
| --- | --- |
| **Keyboard controls** | W/A/S/D steer the snake, with immediate reversals blocked against the last completed move. |
| **Food and growth** | Eating adds one segment and one point. Food appears only on an empty cell. |
| **Repeatable food generation** | Nine board switches choose the seed for an LFSR that generates food candidates. |
| **Collision detection** | Wall and body checks block an invalid move before it reaches the position registers. |
| **Pause and resume** | Space freezes movement while the display keeps refreshing. Holding Space toggles only once. |
| **VGA and score output** | A 15 × 17 checkerboard, colored snake and food, and a decimal score on HEX2–HEX0. |

---

## How the game works

The snake starts with **four segments**, facing right, from head `(3, 8)` to tail `(0, 8)`. Each movement tick advances it by one cell in the selected direction.

- Collect food to increase the length and score, up to **255 segments** and **251 points**.
- Avoid walls and your own body. A collision freezes the snake at its last valid position until reset.
- Press **KEY0** to restart, clear the score and pause flag, and load the selected seed.

Coordinates start at `(0, 0)` in the top-left corner. X increases rightward from 0 to 14; Y increases downward from 0 to 16.

## High-level block diagram

![System architecture: keyboard input feeds game logic, which supplies the renderer and score display.](docs/images/system-architecture.png)

`snake_top.v` connects the board inputs and outputs. Within `game.v`, the movement counter, game-state controller, snake body, and food generator cooperate to update the game. The renderer reads segment coordinates through `read_index`, while the score counter responds to the `food_eaten` pulse.

---

## Snake body

![Snake body coordinate shift registers.](docs/images/snake-body.png)

`snake_body.v` stores 255 coordinate pairs in two arrays: four bits for X and five bits for Y. `length` determines how many entries are active. Index 0 is the head; index `length - 1` is the tail.

On each valid move, every body segment copies the previous coordinates of the segment ahead of it, and the head loads its calculated next position. Nonblocking assignments let all segments copy the old values on the same clock edge. When food is eaten, one additional entry receives the old tail position, increasing the active length by one.

---

## Movement and collisions

![Movement counter and collision gating.](docs/images/movement-timing.png)

Game registers use the **50 MHz board clock**. `move_tick` is a one-cycle enable produced every **10,000,000 clock cycles**. Keyboard input can change the requested direction between ticks, but stored positions change only on an allowed move.

Before that move, combinational logic calculates the next head position and checks the walls and body. The two-state controller allows the update only when the game is `PLAYING` and no collision is present. A collision on a movement tick enters `GAME_OVER` without storing the invalid position.

The tail has a special case: moving into its current cell is allowed when the snake is not growing, because the tail moves away on that same update. When growing, the tail remains occupied and must be included in collision checks.

The keyboard keeps requested direction separate from the last actual movement direction. With the encoding right=`00`, left=`01`, up=`10`, down=`11`, XOR with `01` gives the opposite direction for reversal rejection.

---

## Food generation

![Nine-bit LFSR with switch-selected seed, XOR feedback, and food-coordinate generation.](docs/images/lfsr.png)

`lfsr.v` uses a nine-bit linear feedback shift register with XOR feedback from bits 8 and 4. The seed comes from `SW[8:0]` on reset; an all-zero switch setting loads seed 1 to avoid locking the LFSR at zero.

The generator subtracts one from its nonzero state before splitting the result into X and Y. This makes `(0, 0)` reachable. `food_placement.v` rejects candidates outside the board or occupied by the snake, trying another candidate on subsequent board-clock cycles. Once accepted, food stays fixed until eaten. The same seed and sequence of game moves reproduce the same food sequence.

---

## Keyboard input

![PS/2 keyboard receiver, direction selection, and pause logic.](docs/images/keyboard.png)

`ps2_keyboard.v` synchronizes the keyboard signals to the board clock, collects bits on detected PS/2 clock falling edges, and validates the start bit, odd parity, and stop bit. It handles release (`F0`) and extended (`E0`) prefixes before accepting normal W/A/S/D presses. Space uses a held-key flag to suppress repeat toggles.

---

## VGA display

- **Green checkerboard:** two alternating shades distinguish neighboring cells.
- **Blue head and red body:** show the snake's position and path.
- **Brown food:** a 5 × 5 square inside its grid cell.

![Grid lookup and pixel painting logic.](docs/images/vga-renderer.png)

`snake_renderer.v` continuously alternates between `LOOKUP` and `PAINT`. For each cell, it reads snake segments to choose the head, body, or background color, then writes the cell's **7 × 7 pixels**. Food occupies a 5 × 5 square within its cell. The grid covers 105 × 119 logical pixels, starting at X=27 in the **160 × 120 framebuffer**, with **nine-bit RGB color**. The course VGA adapter scales this framebuffer to the monitor's 640 × 480 output.

---

## Controls

| Input | Action |
| --- | --- |
| **W** | Move up |
| **A** | Move left |
| **S** | Move down |
| **D** | Move right |
| **Space** | Toggle pause/resume; holding the key toggles only once |
| **KEY0** | Restart the game, reset the score, load the seed, and clear pause |
| **KEY1** | Reset the VGA timing separately |
| **SW[8:0]** | Select the food-generation seed, sampled on game reset |

Direction stays selected after a key is released. Immediate reversals are rejected against the direction of the last completed move. Arrow keys are not mapped.

While paused, the movement counter holds its value, preserving the time remaining before the next move. The display keeps refreshing. Pausing does not restart a round that has already ended.

The score appears as hundreds, tens, and ones on **HEX2, HEX1, and HEX0**.

### Try it

1. After programming, set SW[8:0] to a seed. All switches off uses seed 1.
2. Press and release KEY1 to initialize VGA, then KEY0 to start the game.
3. Use W/A/S/D to collect food. Watch the body grow and HEX0 increase.
4. Press Space to pause, then press it again to resume.
5. After a collision, press KEY0 to play again with the selected seed.

---

## Modules

| File | Responsibility |
| --- | --- |
| [`snake_top.v`](snake_top.v) | Board wiring, decimal score conversion, and display connections |
| [`game.v`](game.v) | Next-head calculation, wall checks, eating logic, and game integration |
| [`game_state.v`](game_state.v) | `PLAYING` / `GAME_OVER` controller and movement permission |
| [`movement_counter.v`](movement_counter.v) | Movement interval and pause handling |
| [`snake_body.v`](snake_body.v) | Segment storage, growth, body collisions, and occupancy queries |
| [`lfsr.v`](lfsr.v) | Switch-seeded pseudorandom food candidates |
| [`food_placement.v`](food_placement.v) | Candidate rejection and food-position storage |
| [`ps2_keyboard.v`](ps2_keyboard.v) | PS/2 reception, direction selection, reversal rejection, and pause |
| [`snake_renderer.v`](snake_renderer.v) | Grid, snake, and food pixel generation |
| [`score_counter.v`](score_counter.v) | Food count, capped at 251 |
| [`seven_seg_decoder.v`](seven_seg_decoder.v) | Decimal digit to seven-segment output |
| `vga_adapter.v`, `vga_address_translator.v`, `vga_controller.v`, `vga_pll.v` | Supplied course VGA support |
| [`tests/`](tests/) | ModelSim waveform testbenches and launch scripts |
| [`docs/images/`](docs/images/) | Architecture and design diagrams |

## Hardware requirements

- DE1-SoC board, power supply, and USB-Blaster programming connection.
- PS/2 keyboard connected to the board and a VGA monitor.
- Quartus with Cyclone V device support.
- DE1-SoC pin assignments from the course materials or board documentation.

This repository contains the RTL sources. Quartus project files (`.qpf` and `.qsf`) and compiled programming files (`.sof`) are not included; keep your board configuration in a local Quartus project.

---

## Credits

Inspired by classic Snake.

The VGA uses files provided by the University of Toronto's ECE241 course.
