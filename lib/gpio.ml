(** GPIO character device API *)

open Ctypes

open Unsigned

type chip = {
  fd: Unix.file_descr;
  chip_path: string;
}

type line = {
  chip: chip;
  offset: int;
  line_fd: Unix.file_descr;
  is_output: bool;
}

type direction = Input | Output
type pull = PullNone | PullUp | PullDown

exception GPIO_Error of string

(* GPIO v2 ioctl request codes - int32 for 32-bit compatibility *)
let gpio_v2_get_line_ioctl        = 0xC250B407l
let gpio_v2_line_set_values_ioctl = 0xC010B40Fl
let gpio_v2_line_get_values_ioctl = 0xC010B40El

(* GPIO line flags - these are BIT POSITIONS, not values *)
let gpio_v2_line_flag_input = 0x04L           (* 1 << 2 *)
let gpio_v2_line_flag_output = 0x08L          (* 1 << 3 *)
let gpio_v2_line_flag_bias_pull_up = 0x100L   (* 1 << 8 *)
let gpio_v2_line_flag_bias_pull_down = 0x200L (* 1 << 9 *)
let gpio_v2_line_flag_bias_disabled = 0x400L  (* 1 << 10 *)

(** Detect GPIO chip
    Automatically detects available GPIO chip by trying common paths
    @return Path to GPIO chip device
*)
let detect_gpio_chip () =
  let try_chip chip_path =
    try
      let fd = Unix.openfile chip_path [Unix.O_RDONLY] 0o666 in
      Unix.close fd;
      Some chip_path
    with _ -> None
  in
  match try_chip "/dev/gpiochip4" with
  | Some path -> path
  | None ->
      match try_chip "/dev/gpiochip0" with
      | Some path -> path
      | None -> raise (GPIO_Error "No GPIO chip found")

(** Open a GPIO chip
    @param chip_path Optional path to GPIO chip (auto-detects if not specified)
    @return Chip handle
*)
let open_chip ?(chip_path=None) () =
  let path = match chip_path with
    | Some p -> p
    | None -> detect_gpio_chip ()
  in
  try
    let fd = Unix.openfile path [Unix.O_RDWR] 0o666 in
    { fd; chip_path = path }
  with
  | Unix.Unix_error (err, _, _) ->
      raise (GPIO_Error (Printf.sprintf "Failed to open %s: %s"
                        path (Unix.error_message err)))

(** Close the GPIO chip
    @param chip Chip handle
*)
let close_chip chip =
  Unix.close chip.fd

(** Request a GPIO line using raw bytes
    @param chip Chip handle
    @param offset GPIO line offset (pin number)
    @param dir Direction (Input or Output)
    @param pull Pull resistor configuration (default: PullNone)
    @param consumer Consumer name for the line (default: "ocaml-gpio")
    @return Line handle
*)
let request_line chip offset dir ?(pull=PullNone) ?(consumer="ocaml-gpio") () =
  try
    (* Allocate 592 bytes (size of gpio_v2_line_request) and zero it *)
    let buffer = allocate_n uint8_t ~count:592 in

    (* Zero the buffer *)
    for i = 0 to 591 do
      (buffer +@ i) <-@ UInt8.of_int 0
    done;

    (* Set fields at correct offsets:
       - offsets[0] at byte 0
       - consumer at byte 256
       - config.flags at byte 288
       - num_lines at byte 560
       - fd at byte 588 (output from kernel)
    *)

    (* Set offset *)
    let offset_ptr = from_voidp uint32_t (to_voidp buffer) in
    offset_ptr <-@ UInt32.of_int offset;

    (* Set consumer string *)
    let consumer_ptr = from_voidp char (to_voidp (buffer +@ 256)) in
    String.iteri (fun i c ->
      if i < 31 then
        (consumer_ptr +@ i) <-@ c
    ) consumer;

    (* Set flags *)
    let dir_flag = match dir with
      | Input -> gpio_v2_line_flag_input
      | Output -> gpio_v2_line_flag_output
    in
    let pull_flag = match pull with
      | PullNone -> gpio_v2_line_flag_bias_disabled
      | PullUp -> gpio_v2_line_flag_bias_pull_up
      | PullDown -> gpio_v2_line_flag_bias_pull_down
    in
    let flags = Int64.logor dir_flag pull_flag in

    let flags_ptr = from_voidp uint64_t (to_voidp (buffer +@ 288)) in
    flags_ptr <-@ UInt64.of_int64 flags;

    (* Set num_lines = 1 *)
    let num_lines_ptr = from_voidp uint32_t (to_voidp (buffer +@ 560)) in
    num_lines_ptr <-@ UInt32.of_int 1;

    (* Call ioctl *)
    let chip_fd_int = Ioctl.fd_to_int chip.fd in
    Ioctl.ioctl chip_fd_int gpio_v2_get_line_ioctl (to_voidp buffer);

    (* Read the fd field at offset 588 *)
    let fd_ptr = from_voidp int32_t (to_voidp (buffer +@ 588)) in
    let line_fd_int = Int32.to_int !@fd_ptr in

    if line_fd_int < 0 then
      raise (GPIO_Error (Printf.sprintf "Failed to get line fd: %d" line_fd_int));

    let line_fd : Unix.file_descr = Obj.magic line_fd_int in

    { chip; offset; line_fd; is_output = (dir = Output) }
  with
  | Failure msg ->
      raise (GPIO_Error (Printf.sprintf "Failed to request line %d: %s" offset msg))
  | e ->
      raise (GPIO_Error (Printf.sprintf "Failed to request line %d: %s"
                        offset (Printexc.to_string e)))

(** Release a GPIO line
    @param line Line handle to release
*)
let release_line line =
  Unix.close line.line_fd

(** Write value to an output line
    @param line Line handle (must be configured as output)
    @param value Boolean value to write (true = high, false = low)
*)
let write line value =
  if not line.is_output then
    raise (GPIO_Error "Cannot write to input line");

  try
    (* Allocate 16 bytes for gpio_v2_line_values *)
    let buffer = allocate_n uint8_t ~count:16 in

    (* Zero it *)
    for i = 0 to 15 do
      (buffer +@ i) <-@ UInt8.of_int 0
    done;

    (* Set bits (offset 0) *)
    let bits_ptr = from_voidp uint64_t (to_voidp buffer) in
    bits_ptr <-@ UInt64.of_int (if value then 1 else 0);

    (* Set mask (offset 8) *)
    let mask_ptr = from_voidp uint64_t (to_voidp (buffer +@ 8)) in
    mask_ptr <-@ UInt64.of_int 1;

    (* Call ioctl *)
    let line_fd_int = Ioctl.fd_to_int line.line_fd in
    Ioctl.ioctl line_fd_int gpio_v2_line_set_values_ioctl (to_voidp buffer);
  with
  | Failure msg ->
      raise (GPIO_Error (Printf.sprintf "Failed to write line %d: %s" line.offset msg))
  | e ->
      raise (GPIO_Error (Printf.sprintf "Failed to write line %d: %s"
                        line.offset (Printexc.to_string e)))

(** Read value from an input line
    @param line Line handle (must be configured as input)
    @return Boolean value read (true = high, false = low)
*)
let read line =
  if line.is_output then
    raise (GPIO_Error "Cannot read from output line");

  try
    let buffer = allocate_n uint8_t ~count:16 in

    for i = 0 to 15 do
      (buffer +@ i) <-@ UInt8.of_int 0
    done;

    (* Set mask *)
    let mask_ptr = from_voidp uint64_t (to_voidp (buffer +@ 8)) in
    mask_ptr <-@ UInt64.of_int 1;

    (* Call ioctl *)
    let line_fd_int = Ioctl.fd_to_int line.line_fd in
    Ioctl.ioctl line_fd_int gpio_v2_line_get_values_ioctl (to_voidp buffer);

    (* Read bits *)
    let bits_ptr = from_voidp uint64_t (to_voidp buffer) in
    let bits = UInt64.to_int64 !@bits_ptr in
    Int64.logand bits 1L = 1L
  with
  | Failure msg ->
      raise (GPIO_Error (Printf.sprintf "Failed to read line %d: %s" line.offset msg))
  | e ->
      raise (GPIO_Error (Printf.sprintf "Failed to read line %d: %s"
                        line.offset (Printexc.to_string e)))

(** Setup a GPIO line as output (convenience function)
    @param chip Chip handle
    @param pin GPIO line offset
    @return Line handle
*)
let setup_output chip pin =
  request_line chip pin Output ()

(** Setup a GPIO line as input (convenience function)
    @param chip Chip handle
    @param pin GPIO line offset
    @param pull Pull resistor configuration (default: PullNone)
    @return Line handle
*)
let setup_input chip pin ?(pull=PullNone) () =
  request_line chip pin Input ~pull ()

(** Cleanup multiple GPIO lines
    @param lines List of line handles to release
*)
let cleanup lines =
  List.iter release_line lines
