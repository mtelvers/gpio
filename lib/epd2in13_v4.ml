(** Waveshare 2.13inch e-Paper V4 driver (122x250 pixels) *)

(* Display dimensions *)
let width = 122
let height = 250

(* Calculate line width in bytes - must round up to byte boundary *)
let line_width_bytes = (width + 7) / 8  (* = 16 bytes for 122 pixels *)

(** Initialize display with standard refresh mode *)
let init dev =
  (* Hardware reset *)
  Epaper.reset dev;

  (* Wait for ready *)
  Epaper.wait_busy dev ();

  (* Software reset *)
  Epaper.send_command dev 0x12;
  Epaper.wait_busy dev ();

  (* Driver output control *)
  Epaper.send_command dev 0x01;
  Epaper.send_data dev 0xf9;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;

  (* Data entry mode *)
  Epaper.send_command dev 0x11;
  Epaper.send_data dev 0x03;

  (* Set window *)
  Epaper.send_command dev 0x44;  (* SET_RAM_X_ADDRESS_START_END_POSITION *)
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((width - 1) lsr 3);

  Epaper.send_command dev 0x45;  (* SET_RAM_Y_ADDRESS_START_END_POSITION *)
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((height - 1) land 0xFF);
  Epaper.send_data dev ((height - 1) lsr 8);

  (* Set cursor *)
  Epaper.send_command dev 0x4E;  (* SET_RAM_X_ADDRESS_COUNTER *)
  Epaper.send_data dev 0x00;

  Epaper.send_command dev 0x4F;  (* SET_RAM_Y_ADDRESS_COUNTER *)
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;

  (* Border waveform *)
  Epaper.send_command dev 0x3c;
  Epaper.send_data dev 0x05;

  (* Display update control *)
  Epaper.send_command dev 0x21;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x80;

  (* Temperature sensor *)
  Epaper.send_command dev 0x18;
  Epaper.send_data dev 0x80;

  Epaper.wait_busy dev ()

(** Initialize display with fast refresh mode *)
let init_fast dev =
  (* Hardware reset *)
  Epaper.reset dev;

  (* Software reset *)
  Epaper.send_command dev 0x12;
  Epaper.wait_busy dev ();

  (* Temperature sensor *)
  Epaper.send_command dev 0x18;
  Epaper.send_data dev 0x80;

  (* Data entry mode *)
  Epaper.send_command dev 0x11;
  Epaper.send_data dev 0x03;

  (* Set window *)
  Epaper.send_command dev 0x44;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((width - 1) lsr 3);

  Epaper.send_command dev 0x45;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((height - 1) land 0xFF);
  Epaper.send_data dev ((height - 1) lsr 8);

  (* Set cursor *)
  Epaper.send_command dev 0x4E;
  Epaper.send_data dev 0x00;

  Epaper.send_command dev 0x4F;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;

  (* Load temperature value *)
  Epaper.send_command dev 0x22;
  Epaper.send_data dev 0xB1;
  Epaper.send_command dev 0x20;
  Epaper.wait_busy dev ();

  (* Write to temperature register *)
  Epaper.send_command dev 0x1A;
  Epaper.send_data dev 0x64;
  Epaper.send_data dev 0x00;

  (* Load temperature value *)
  Epaper.send_command dev 0x22;
  Epaper.send_data dev 0x91;
  Epaper.send_command dev 0x20;
  Epaper.wait_busy dev ()

(** Turn on display (standard mode) *)
let turn_on_display dev =
  Epaper.send_command dev 0x22;  (* Display Update Control *)
  Epaper.send_data dev 0xf7;
  Epaper.send_command dev 0x20;  (* Activate Display Update Sequence *)
  Epaper.wait_busy dev ()

(** Turn on display (fast mode) *)
let turn_on_display_fast dev =
  Epaper.send_command dev 0x22;  (* Display Update Control *)
  Epaper.send_data dev 0xC7;
  Epaper.send_command dev 0x20;  (* Activate Display Update Sequence *)
  Epaper.wait_busy dev ()

(** Clear display to specified color
    @param dev Device handle
    @param color 0xFF for white, 0x00 for black
*)
let clear dev color =
  let buffer = List.init (line_width_bytes * height) (fun _ -> color) in

  Epaper.send_command dev 0x24;  (* WRITE_RAM *)
  Epaper.send_data_list dev buffer;
  turn_on_display dev

(** Display image buffer
    @param dev Device handle
    @param buffer Image data (line_width_bytes * height bytes, 1 bit per pixel)
*)
let display dev buffer =
  Epaper.send_command dev 0x24;  (* WRITE_RAM *)
  Epaper.send_data_list dev buffer;
  turn_on_display dev

(** Display image buffer with fast refresh
    @param dev Device handle
    @param buffer Image data
*)
let display_fast dev buffer =
  Epaper.send_command dev 0x24;  (* WRITE_RAM *)
  Epaper.send_data_list dev buffer;
  turn_on_display_fast dev

(** Create a simple test pattern *)
let create_test_pattern () =
  List.init (line_width_bytes * height) (fun i ->
    let row = i / line_width_bytes in
    let col = i mod line_width_bytes in
    (* Create alternating pattern *)
    if (row / 20 + col) mod 2 = 0 then 0xFF else 0x00
  )

(** Set base image for partial update
    Writes same image to both RAM buffers (0x24 and 0x26)
    This sets the reference image for partial updates
*)
let display_partial_base dev buffer =
  Epaper.send_command dev 0x24;  (* WRITE_RAM - new image *)
  Epaper.send_data_list dev buffer;

  Epaper.send_command dev 0x26;  (* WRITE_RAM - old image for comparison *)
  Epaper.send_data_list dev buffer;

  turn_on_display dev

(** Partial update - only updates pixels that differ from base
    Much faster and less flicker than fast refresh
*)
let display_partial dev buffer =
  (* Reset *)
  Epaper.reset dev;

  (* Border waveform *)
  Epaper.send_command dev 0x3C;
  Epaper.send_data dev 0x80;

  (* Driver output control *)
  Epaper.send_command dev 0x01;
  Epaper.send_data dev 0xF9;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;

  (* Data entry mode *)
  Epaper.send_command dev 0x11;
  Epaper.send_data dev 0x03;

  (* Set window *)
  Epaper.send_command dev 0x44;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((width - 1) lsr 3);

  Epaper.send_command dev 0x45;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev ((height - 1) land 0xFF);
  Epaper.send_data dev ((height - 1) lsr 8);

  (* Set cursor *)
  Epaper.send_command dev 0x4E;
  Epaper.send_data dev 0x00;

  Epaper.send_command dev 0x4F;
  Epaper.send_data dev 0x00;
  Epaper.send_data dev 0x00;

  (* Write new image *)
  Epaper.send_command dev 0x24;  (* WRITE_RAM *)
  Epaper.send_data_list dev buffer;

  (* Turn on display with partial update *)
  Epaper.send_command dev 0x22;
  Epaper.send_data dev 0xFF;  (* Partial update sequence *)
  Epaper.send_command dev 0x20;
  Epaper.wait_busy dev ()

(** Sleep mode *)
let sleep dev =
  Epaper.send_command dev 0x10;  (* Deep sleep mode *)
  Epaper.send_data dev 0x01
