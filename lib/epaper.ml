(** Generic ePaper display driver for Waveshare displays *)

exception EPaper_Error of string

(** Pin configuration *)
type pins = {
  rst: int;   (* Reset pin *)
  dc: int;    (* Data/Command pin *)
  cs: int;    (* Chip select pin *)
  busy: int;  (* Busy status pin *)
  pwr: int;   (* Power pin *)
}

(** Default pin configuration for Waveshare HAT *)
let default_pins = {
  rst = 17;
  dc = 25;
  cs = 8;
  busy = 24;
  pwr = 18;
}

(** Device handle *)
type device = {
  spi: Spi.device;
  pins: pins;
  gpio_chip: Gpio.chip;
  rst_pin: Gpio.line;
  dc_pin: Gpio.line;
  cs_pin: Gpio.line option;  (* None for hardware SPI *)
  busy_pin: Gpio.line;
  pwr_pin: Gpio.line;
}

(** Initialize ePaper device
    @param pins Pin configuration (uses default_pins if not specified)
    @param spi_device Path to SPI device (default: "/dev/spidev0.0")
    @param speed_hz SPI speed in Hz (default: 4000000)
    @param use_hw_cs Use hardware CS (true for /dev/spidev, false for software SPI)
    @return Device handle
*)
let init ?(pins=default_pins) ?(spi_device="/dev/spidev0.0") ?(speed_hz=4000000) ?(use_hw_cs=true) () =
  try
    (* Open SPI *)
    let spi = Spi.open_device ~speed_hz spi_device in

    (* Open GPIO chip *)
    let gpio_chip = Gpio.open_chip () in

    (* Setup GPIO pins *)
    let rst_pin = Gpio.setup_output gpio_chip pins.rst in
    let dc_pin = Gpio.setup_output gpio_chip pins.dc in

    (* Only setup CS pin if not using hardware CS *)
    let cs_pin =
      if use_hw_cs then
        None
      else
        let pin = Gpio.setup_output gpio_chip pins.cs in
        Gpio.write pin true;  (* CS high (inactive) *)
        Some pin
    in

    let busy_pin = Gpio.setup_input gpio_chip pins.busy () in
    let pwr_pin = Gpio.setup_output gpio_chip pins.pwr in

    (* Power on *)
    Gpio.write pwr_pin true;
    Unix.sleepf 0.1;

    { spi; pins; gpio_chip; rst_pin; dc_pin; cs_pin; busy_pin; pwr_pin }
  with
  | Spi.SPI_Error msg -> raise (EPaper_Error ("SPI error: " ^ msg))
  | Gpio.GPIO_Error msg -> raise (EPaper_Error ("GPIO error: " ^ msg))

(** Hardware reset *)
let reset dev =
  Gpio.write dev.rst_pin true;
  Unix.sleepf 0.02;
  Gpio.write dev.rst_pin false;
  Unix.sleepf 0.002;
  Gpio.write dev.rst_pin true;
  Unix.sleepf 0.02

(** Wait until display is not busy *)
let wait_busy dev ?(timeout=10.0) () =
  let start_time = Unix.gettimeofday () in
  let rec wait () =
    if Unix.gettimeofday () -. start_time > timeout then
      raise (EPaper_Error "Timeout waiting for display")
    else if Gpio.read dev.busy_pin then  (* 1: busy, 0: idle *)
      (Unix.sleepf 0.01; wait ())
  in
  wait ()

(** Send a command byte *)
let send_command dev cmd =
  try
    Gpio.write dev.dc_pin false;  (* Command mode *)
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin false  (* Select device *)
     | None -> ());
    Spi.write_bytes dev.spi [cmd];
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin true   (* Deselect device *)
     | None -> ())
  with Spi.SPI_Error msg ->
    raise (EPaper_Error ("Failed to send command: " ^ msg))

(** Send a single data byte *)
let send_data dev data =
  try
    Gpio.write dev.dc_pin true;   (* Data mode *)
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin false
     | None -> ());
    Spi.write_bytes dev.spi [data];
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin true
     | None -> ())
  with Spi.SPI_Error msg ->
    raise (EPaper_Error ("Failed to send data: " ^ msg))

(** Send multiple data bytes *)
let send_data_list dev data =
  if List.length data = 0 then ()
  else try
    Gpio.write dev.dc_pin true;   (* Data mode *)
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin false
     | None -> ());
    Spi.write_bytes dev.spi data;
    (match dev.cs_pin with
     | Some pin -> Gpio.write pin true
     | None -> ())
  with Spi.SPI_Error msg ->
    raise (EPaper_Error ("Failed to send data: " ^ msg))

(** Power off display *)
let power_off dev =
  send_command dev 0x02;  (* Power off command *)
  wait_busy dev ();
  send_command dev 0x07;  (* Deep sleep *)
  send_data dev 0xA5

(** Close device and cleanup *)
let close dev =
  Gpio.write dev.pwr_pin false;  (* Power off *)
  let pins_to_cleanup = match dev.cs_pin with
    | Some cs -> [dev.rst_pin; dev.dc_pin; cs; dev.busy_pin; dev.pwr_pin]
    | None -> [dev.rst_pin; dev.dc_pin; dev.busy_pin; dev.pwr_pin]
  in
  Gpio.cleanup pins_to_cleanup;
  Gpio.close_chip dev.gpio_chip;
  Spi.close_device dev.spi
