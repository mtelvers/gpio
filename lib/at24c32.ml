(** AT24C32 EEPROM driver - 32Kbit (4KB) I2C EEPROM *)

exception AT24C32_Error of string

(** EEPROM configuration *)
let memory_size = 4096      (* 4KB total *)
let page_size = 32          (* 32-byte pages *)
let write_delay = 0.005     (* 5ms write cycle time *)

type device = {
  fd: Unix.file_descr;
  address: int;
}

(** Open AT24C32 device
    @param bus I2C bus number (typically 1 on Raspberry Pi)
    @param address Device address (0x50-0x57 depending on A0,A1,A2 pins)
*)
let open_device bus address =
  if address < 0x50 || address > 0x57 then
    raise (AT24C32_Error "Invalid address: must be 0x50-0x57");
  try
    let fd = I2c.open_device bus in
    I2c.set_slave_address fd address;
    { fd; address }
  with I2c.I2C_Error msg ->
    raise (AT24C32_Error msg)

(** Write a single byte to EEPROM
    @param dev Device handle
    @param addr Memory address (0-4095)
    @param value Byte value to write
*)
let write_byte dev addr value =
  if addr < 0 || addr >= memory_size then
    raise (AT24C32_Error "Address out of range");
  if value < 0 || value > 255 then
    raise (AT24C32_Error "Value out of range");

  try
    (* AT24C32 uses 16-bit addressing *)
    let addr_high = (addr lsr 8) land 0xFF in
    let addr_low = addr land 0xFF in
    I2c.write_bytes dev.fd [addr_high; addr_low; value];
    Unix.sleepf write_delay  (* Wait for write cycle to complete *)
  with I2c.I2C_Error msg ->
    raise (AT24C32_Error msg)

(** Read a single byte from EEPROM
    @param dev Device handle
    @param addr Memory address (0-4095)
    @return Byte value
*)
let read_byte dev addr =
  if addr < 0 || addr >= memory_size then
    raise (AT24C32_Error "Address out of range");

  try
    (* Set read address *)
    let addr_high = (addr lsr 8) land 0xFF in
    let addr_low = addr land 0xFF in
    I2c.write_bytes dev.fd [addr_high; addr_low];
    (* Read byte *)
    I2c.read_byte dev.fd
  with I2c.I2C_Error msg ->
    raise (AT24C32_Error msg)

(** Write multiple bytes to EEPROM (handles page boundaries)
    @param dev Device handle
    @param addr Starting memory address
    @param values List of byte values to write
*)
let write_bytes dev addr values =
  let rec write_page start_addr remaining =
    match remaining with
    | [] -> ()
    | _ ->
        (* Calculate how many bytes we can write in this page *)
        let page_offset = start_addr mod page_size in
        let bytes_in_page = min (page_size - page_offset) (List.length remaining) in
        let this_page, rest =
          let rec split n acc lst =
            if n = 0 then (List.rev acc, lst)
            else match lst with
            | [] -> (List.rev acc, [])
            | h::t -> split (n-1) (h::acc) t
          in split bytes_in_page [] remaining
        in

        (* Write this page *)
        let addr_high = (start_addr lsr 8) land 0xFF in
        let addr_low = start_addr land 0xFF in
        I2c.write_bytes dev.fd (addr_high :: addr_low :: this_page);
        Unix.sleepf write_delay;

        (* Continue with next page *)
        write_page (start_addr + bytes_in_page) rest
  in

  if addr < 0 || addr >= memory_size then
    raise (AT24C32_Error "Address out of range");
  if addr + List.length values > memory_size then
    raise (AT24C32_Error "Write would exceed memory size");

  try
    write_page addr values
  with I2c.I2C_Error msg ->
    raise (AT24C32_Error msg)

(** Read multiple bytes from EEPROM
    @param dev Device handle
    @param addr Starting memory address
    @param count Number of bytes to read
    @return List of byte values
*)
let read_bytes dev addr count =
  if addr < 0 || addr >= memory_size then
    raise (AT24C32_Error "Address out of range");
  if count < 0 || addr + count > memory_size then
    raise (AT24C32_Error "Read would exceed memory size");

  try
    (* Set read address *)
    let addr_high = (addr lsr 8) land 0xFF in
    let addr_low = addr land 0xFF in
    I2c.write_bytes dev.fd [addr_high; addr_low];
    (* Read bytes *)
    I2c.read_bytes dev.fd count
  with I2c.I2C_Error msg ->
    raise (AT24C32_Error msg)

(** Write a string to EEPROM
    @param dev Device handle
    @param addr Starting memory address
    @param str String to write (will be null-terminated)
*)
let write_string dev addr str =
  let bytes = List.init (String.length str + 1) (fun i ->
    if i < String.length str then Char.code str.[i]
    else 0
  ) in
  write_bytes dev addr bytes

(** Read a null-terminated string from EEPROM
    @param dev Device handle
    @param addr Starting memory address
    @param max_length Maximum string length to read
    @return String (without null terminator)
*)
let read_string dev addr max_length =
  let bytes = read_bytes dev addr max_length in
  let rec find_null i = function
    | [] -> i
    | 0 :: _ -> i
    | _ :: rest -> find_null (i + 1) rest
  in
  let str_length = find_null 0 bytes in
  let str_bytes = List.filteri (fun i _ -> i < str_length) bytes in
  String.init (List.length str_bytes) (fun i -> Char.chr (List.nth str_bytes i))

(** Clear a region of EEPROM (fill with 0xFF)
    @param dev Device handle
    @param addr Starting address
    @param count Number of bytes to clear
*)
let clear dev addr count =
  let ff_bytes = List.init count (fun _ -> 0xFF) in
  write_bytes dev addr ff_bytes

(** Close the device *)
let close_device dev =
  I2c.close_device dev.fd
