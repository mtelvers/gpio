(** MAX7219 LED Matrix Driver
    Supports daisy-chained 8x8 LED matrix displays *)

exception MAX7219_Error of string

(** MAX7219 register addresses *)
let reg_noop        = 0x00
let reg_digit0      = 0x01
let reg_digit1      = 0x02
let reg_digit2      = 0x03
let reg_digit3      = 0x04
let reg_digit4      = 0x05
let reg_digit5      = 0x06
let reg_digit6      = 0x07
let reg_digit7      = 0x08
let reg_decode_mode = 0x09
let reg_intensity   = 0x0A
let reg_scan_limit  = 0x0B
let reg_shutdown    = 0x0C
let reg_test        = 0x0F

type device = {
  spi: Spi.device;
  num_devices: int;
  mutable buffer: int array array;  (* [device][row] *)
}

(** Send command to all devices in chain
    @param dev Device handle
    @param reg Register address
    @param value Data value
*)
let send_all dev reg value =
  try
    let data = List.init dev.num_devices (fun _ -> [reg; value]) |> List.flatten in
    Spi.write_bytes dev.spi data;
    Unix.sleepf 0.001  (* Small delay for stability *)
  with Spi.SPI_Error msg ->
    raise (MAX7219_Error msg)

(** Send command to specific device in chain
    @param dev Device handle
    @param device_index Device index (0 = rightmost, num_devices-1 = leftmost)
    @param reg Register address
    @param value Data value
*)
let send_to_device dev device_index reg value =
  try
    if device_index < 0 || device_index >= dev.num_devices then
      raise (MAX7219_Error "Device index out of range");

    (* Build command list: NOOP for all devices except target *)
    let data = List.init dev.num_devices (fun i ->
      if i = device_index then [reg; value]
      else [reg_noop; 0x00]
    ) |> List.flatten in
    Spi.write_bytes dev.spi data;
    Unix.sleepf 0.001
  with Spi.SPI_Error msg ->
    raise (MAX7219_Error msg)

(** Initialize MAX7219 device(s)
    @param spi_device Path to SPI device (e.g., "/dev/spidev0.0")
    @param num_devices Number of daisy-chained devices
    @param speed_hz SPI speed in Hz (default: 1000000)
    @return Device handle
*)
let init ?(speed_hz=1000000) spi_device num_devices =
  if num_devices < 1 || num_devices > 8 then
    raise (MAX7219_Error "Number of devices must be 1-8");

  try
    let spi = Spi.open_device ~speed_hz spi_device in
    let buffer = Array.make_matrix num_devices 8 0 in
    let dev = { spi; num_devices; buffer } in

    (* Initialize sequence *)
    send_all dev reg_shutdown 0x00;    (* Shutdown mode *)
    Unix.sleepf 0.01;
    send_all dev reg_test 0x00;        (* Test mode off *)
    Unix.sleepf 0.01;
    send_all dev reg_decode_mode 0x00; (* No BCD decode *)
    Unix.sleepf 0.01;
    send_all dev reg_scan_limit 0x07;  (* Scan all 8 rows *)
    Unix.sleepf 0.01;
    send_all dev reg_intensity 0x02;   (* Low intensity *)
    Unix.sleepf 0.01;

    (* Clear all displays *)
    for row = 0 to 7 do
      send_all dev (reg_digit0 + row) 0x00;
    done;
    Unix.sleepf 0.01;

    send_all dev reg_shutdown 0x01;    (* Normal operation *)
    Unix.sleepf 0.01;

    dev
  with Spi.SPI_Error msg ->
    raise (MAX7219_Error msg)

(** Set display intensity
    @param dev Device handle
    @param intensity Brightness level (0-15)
*)
let set_intensity dev intensity =
  if intensity < 0 || intensity > 15 then
    raise (MAX7219_Error "Intensity must be 0-15");
  send_all dev reg_intensity intensity

(** Enable or disable test mode (all LEDs on)
    @param dev Device handle
    @param enable true to enable test mode
*)
let set_test_mode dev enable =
  send_all dev reg_test (if enable then 0x01 else 0x00)

(** Shutdown or wake up display
    @param dev Device handle
    @param shutdown true to shutdown, false for normal operation
*)
let set_shutdown dev shutdown =
  send_all dev reg_shutdown (if shutdown then 0x00 else 0x01)

(** Update a single row on a specific device
    @param dev Device handle
    @param device_index Device index (0 = rightmost)
    @param row Row number (0-7)
    @param pattern Bit pattern for the row
*)
let set_row dev device_index row pattern =
  if row < 0 || row > 7 then
    raise (MAX7219_Error "Row must be 0-7");
  if pattern < 0 || pattern > 255 then
    raise (MAX7219_Error "Pattern must be 0-255");

  dev.buffer.(device_index).(row) <- pattern;
  send_to_device dev device_index (reg_digit0 + row) pattern

(** Update all rows on a specific device
    @param dev Device handle
    @param device_index Device index (0 = rightmost)
    @param rows Array of 8 byte values (one per row)
*)
let set_device dev device_index rows =
  if Array.length rows <> 8 then
    raise (MAX7219_Error "Must provide 8 rows");

  for row = 0 to 7 do
    set_row dev device_index row rows.(row)
  done

(** Clear a specific device
    @param dev Device handle
    @param device_index Device index (0 = rightmost)
*)
let clear_device dev device_index =
  for row = 0 to 7 do
    set_row dev device_index row 0x00
  done

(** Clear all devices
    @param dev Device handle
*)
let clear_all dev =
  for row = 0 to 7 do
    send_all dev (reg_digit0 + row) 0x00;
    for i = 0 to dev.num_devices - 1 do
      dev.buffer.(i).(row) <- 0
    done
  done

(** Set a single pixel
    @param dev Device handle
    @param device_index Device index (0 = rightmost)
    @param row Row (0-7, top to bottom)
    @param col Column (0-7, right to left)
    @param on true to turn on, false to turn off
*)
let set_pixel dev device_index row col on =
  if row < 0 || row > 7 then
    raise (MAX7219_Error "Row must be 0-7");
  if col < 0 || col > 7 then
    raise (MAX7219_Error "Column must be 0-7");

  let current = dev.buffer.(device_index).(row) in
  let bit = 1 lsl col in
  let new_value =
    if on then current lor bit
    else current land (lnot bit)
  in
  set_row dev device_index row new_value

(** Get pixel state
    @param dev Device handle
    @param device_index Device index
    @param row Row (0-7)
    @param col Column (0-7)
    @return true if pixel is on
*)
let get_pixel dev device_index row col =
  if row < 0 || row > 7 || col < 0 || col > 7 then
    raise (MAX7219_Error "Row and column must be 0-7");
  let bit = 1 lsl col in
  (dev.buffer.(device_index).(row) land bit) <> 0

(** Scroll text across all displays (simple demo)
    @param dev Device handle
    @param text Text to scroll (uses simple 5x7 font)
*)
let scroll_pattern dev rows delay_sec =
  let total_cols = dev.num_devices * 8 in

  (* Scroll the pattern from right to left *)
  for offset = 0 to Array.length rows + total_cols - 1 do
    (* Update each device *)
    for device_idx = 0 to dev.num_devices - 1 do
      let display_rows = Array.make 8 0 in
      for row = 0 to 7 do
        let col_in_pattern = offset - (device_idx * 8) in
        if col_in_pattern >= 0 && col_in_pattern < Array.length rows then
          display_rows.(row) <- rows.(col_in_pattern).(row)
      done;
      set_device dev device_idx display_rows
    done;
    Unix.sleepf delay_sec
  done

(** Close the device *)
let close dev =
  clear_all dev;
  set_shutdown dev true;
  Spi.close_device dev.spi
