(** I2C bus scanner - detects I2C devices on the bus *)

let scan_bus bus_number =
  Printf.printf "Scanning I2C bus %d...\n" bus_number;
  Printf.printf "     0  1  2  3  4  5  6  7  8  9  a  b  c  d  e  f\n";

  let fd = I2c.open_device bus_number in

  let scan_address addr =
    if addr < 0x03 || addr > 0x77 then
      "   "
    else begin
      try
        I2c.set_slave_address fd addr;
        (* Try to read a byte - if device exists, it should ACK *)
        let _ = I2c.read_byte fd in
        Printf.sprintf "%02x " addr
      with
      | I2c.I2C_Error _ | Unix.Unix_error _ ->
          "-- "
    end
  in

  let scan_row row =
    Printf.printf "%02x: " (row * 16);
    List.init 16 (fun col -> (row * 16) + col)
    |> List.map scan_address
    |> List.iter (Printf.printf "%s");
    Printf.printf "\n"
  in

  List.init 8 (fun row -> row) |> List.iter scan_row;

  I2c.close_device fd;
  Printf.printf "\nScan complete.\n"

let () =
  Printf.printf "I2C Bus Scanner\n";
  Printf.printf "===============\n\n";

  (* Default to bus 1 on Raspberry Pi *)
  let bus = if Array.length Sys.argv > 1 then
    int_of_string Sys.argv.(1)
  else
    1
  in

  try
    scan_bus bus
  with
  | I2c.I2C_Error msg ->
      Printf.eprintf "I2C Error: %s\n" msg;
      exit 1
  | Unix.Unix_error (err, func, arg) ->
      Printf.eprintf "Unix error in %s(%s): %s\n" func arg (Unix.error_message err);
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
