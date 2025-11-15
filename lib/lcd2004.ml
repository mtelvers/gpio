(** LCD 2004A with I2C backpack (PCF8574) driver

    20 columns x 4 rows character LCD with HD44780 controller
    Typical I2C addresses: 0x27 or 0x3F

    PCF8574 pin mapping to LCD:
    - P0 -> RS (Register Select)
    - P1 -> RW (Read/Write, usually grounded)
    - P2 -> E (Enable)
    - P3 -> Backlight
    - P4-P7 -> D4-D7 (4-bit mode data)
*)

exception LCD_Error of string

type device = {
  fd: Unix.file_descr;
  address: int;
  backlight: bool;
}

(* PCF8574 bit positions *)
let rs_bit = 0x01  (* Register Select: 0=command, 1=data *)
let rw_bit = 0x02  (* Read/Write: 0=write, 1=read *)
let en_bit = 0x04  (* Enable pulse *)
let bl_bit = 0x08  (* Backlight *)

(* HD44780 commands *)
let cmd_clear_display   = 0x01
let cmd_return_home     = 0x02
let cmd_entry_mode_set  = 0x04
let cmd_display_control = 0x08
let cmd_cursor_shift    = 0x10
let cmd_function_set    = 0x20
let cmd_set_cgram_addr  = 0x40
let cmd_set_ddram_addr  = 0x80

(* Entry mode flags *)
let entry_shift_increment = 0x01
let entry_shift_decrement = 0x00
let entry_display_shift   = 0x01
let entry_display_no_shift = 0x00

(* Display control flags *)
let display_on  = 0x04
let display_off = 0x00
let cursor_on   = 0x02
let cursor_off  = 0x00
let blink_on    = 0x01
let blink_off   = 0x00

(* Cursor/Display shift flags *)
let shift_display = 0x08
let shift_cursor  = 0x00
let shift_right   = 0x04
let shift_left    = 0x00

(* Function set flags *)
let func_8bit_mode = 0x10
let func_4bit_mode = 0x00
let func_2line     = 0x08
let func_1line     = 0x00
let func_5x10dots  = 0x04
let func_5x8dots   = 0x00

(** Write byte to PCF8574 *)
let write_byte dev value =
  let byte = value lor (if dev.backlight then bl_bit else 0) in
  I2c.write_bytes dev.fd [byte]

(** Pulse enable bit to latch data *)
let pulse_enable dev byte =
  write_byte dev (byte lor en_bit);
  Unix.sleepf 0.001;  (* 1ms enable pulse *)
  write_byte dev (byte land (lnot en_bit));
  Unix.sleepf 0.001   (* 1ms settle time *)

(** Write 4 bits to LCD *)
let write_4bits dev value is_data =
  let rs_val = if is_data then rs_bit else 0 in
  let byte = (value land 0xF0) lor rs_val in
  write_byte dev byte;
  pulse_enable dev byte

(** Send byte to LCD in 4-bit mode (send high nibble then low nibble) *)
let send dev value is_data =
  write_4bits dev value is_data;
  write_4bits dev (value lsl 4) is_data

(** Send command to LCD *)
let command dev cmd =
  send dev cmd false;
  if cmd = cmd_clear_display || cmd = cmd_return_home then
    Unix.sleepf 0.002  (* Clear and home need 2ms *)
  else
    Unix.sleepf 0.0001  (* Other commands need 100µs *)

(** Send data (character) to LCD *)
let write_char dev ch =
  send dev (Char.code ch) true;
  Unix.sleepf 0.0001  (* 100µs *)

(** Initialize LCD in 4-bit mode
    @param bus I2C bus number (typically 1 on Raspberry Pi)
    @param address I2C address (typically 0x27 or 0x3F)
    @param backlight Initial backlight state (default true)
*)
let init ?(bus=1) ?(address=0x27) ?(backlight=true) () =
  try
    let fd = I2c.open_device bus in
    I2c.set_slave_address fd address;
    let dev = { fd; address; backlight } in

  (* Wait for LCD power-up *)
  Unix.sleepf 0.050;

  (* Initialize in 4-bit mode following HD44780 datasheet *)
  (* Send function set three times in 8-bit mode *)
  write_4bits dev 0x30 false;
  Unix.sleepf 0.0045;
  write_4bits dev 0x30 false;
  Unix.sleepf 0.0045;
  write_4bits dev 0x30 false;
  Unix.sleepf 0.00015;

  (* Switch to 4-bit mode *)
  write_4bits dev 0x20 false;
  Unix.sleepf 0.00015;

  (* Function set: 4-bit, 2-line, 5x8 font *)
  send dev 0x28 false;
  Unix.sleepf 0.00015;

  (* Display control: display on, cursor off, blink off *)
  send dev 0x0C false;
  Unix.sleepf 0.00015;

  (* Clear display *)
  send dev 0x01 false;
  Unix.sleepf 0.002;

  (* Entry mode: increment cursor, no display shift *)
  send dev 0x06 false;
  Unix.sleepf 0.00015;

    dev
  with I2c.I2C_Error msg ->
    raise (LCD_Error msg)

(** Close LCD device *)
let close dev =
  I2c.close_device dev.fd

(** Clear display *)
let clear dev =
  command dev cmd_clear_display

(** Return cursor to home position (0, 0) *)
let home dev =
  command dev cmd_return_home

(** Set cursor position
    @param row Row number (0-3)
    @param col Column number (0-19)
*)
let set_cursor dev row col =
  (* DDRAM addresses for 20x4 LCD *)
  let row_offsets = [| 0x00; 0x40; 0x14; 0x54 |] in
  match row, col with
  | r, _ when r < 0 || r > 3 -> raise (LCD_Error "Row must be 0-3")
  | _, c when c < 0 || c > 19 -> raise (LCD_Error "Column must be 0-19")
  | r, c ->
      let address = row_offsets.(r) + c in
      command dev (cmd_set_ddram_addr lor address)

(** Write string at current cursor position *)
let print dev str =
  String.iter (write_char dev) str

(** Write string at specific position
    @param row Row number (0-3)
    @param col Column number (0-19)
    @param str String to display
*)
let print_at dev row col str =
  set_cursor dev row col;
  print dev str

(** Set backlight on or off *)
let set_backlight dev state =
  let dev' = { dev with backlight = state } in
  write_byte dev' 0;
  dev'

(** Turn display on/off (doesn't clear content) *)
let set_display dev state =
  let flags = if state then display_on else display_off in
  command dev (cmd_display_control lor flags lor cursor_off lor blink_off)

(** Validate custom character location (0-7) *)
let validate_char_location location =
  if location < 0 || location > 7 then
    raise (LCD_Error "Custom character location must be 0-7")

(** Create custom character
    @param location Character code (0-7)
    @param bitmap 8 bytes defining 5x8 character (5 bits per byte)
*)
let create_char dev location bitmap =
  validate_char_location location;
  if Array.length bitmap <> 8 then
    raise (LCD_Error "Character bitmap must be 8 bytes");
  command dev (cmd_set_cgram_addr lor (location lsl 3));
  Array.iter (fun byte -> send dev byte true) bitmap;
  command dev cmd_set_ddram_addr  (* Return to DDRAM *)

(** Write custom character
    @param location Character code (0-7)
*)
let write_custom_char dev location =
  validate_char_location location;
  send dev location true

(** Scroll display left by one position (hardware shift) *)
let scroll_left dev =
  command dev (cmd_cursor_shift lor shift_display lor shift_left)

(** Scroll display right by one position (hardware shift) *)
let scroll_right dev =
  command dev (cmd_cursor_shift lor shift_display lor shift_right)
