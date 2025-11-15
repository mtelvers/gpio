(** Digital clock - displays DS3231 RTC time on MAX7219 LED matrix *)

(** 3-column narrow digit font for LED matrix - cleaner design *)
let digit_font = [|
  (* 0 *)
  [|0x7E; 0x42; 0x7E|];
  (* 1 *)
  [|0x44; 0x7E; 0x40|];
  (* 2 *)
  [|0x72; 0x52; 0x5E|];
  (* 3 *)
  [|0x42; 0x5A; 0x7E|];
  (* 4 *)
  [|0x1E; 0x10; 0x7E|];
  (* 5 *)
  [|0x5E; 0x5A; 0x72|];
  (* 6 *)
  [|0x7E; 0x5A; 0x72|];
  (* 7 *)
  [|0x02; 0x62; 0x1E|];
  (* 8 *)
  [|0x7E; 0x5A; 0x7E|];
  (* 9 *)
  [|0x5E; 0x5A; 0x7E|];
|]

(** Colon separator (1 column wide) *)
let colon = [|0x24|]

(** Convert display buffer to device format
    @param buffer Array of 32 column values (one per column across all displays)
    @return Array of 4 devices, each with 8 rows
*)
let buffer_to_devices buffer =
  let convert_row device_idx row =
    List.init 8 (fun col ->
      let buffer_col = device_idx * 8 + col in
      let bit = if (buffer.(buffer_col) land (1 lsl row)) <> 0 then 1 else 0 in
      bit lsl (7 - col)
    ) |> List.fold_left (lor) 0
  in
  Array.init 4 (fun device_idx ->
    Array.init 8 (fun row -> convert_row device_idx row)
  )

(** Draw a digit into the buffer at specified column
    @param buffer Display buffer (32 columns)
    @param start_col Starting column
    @param digit Digit (0-9)
*)
let draw_digit buffer start_col digit =
  if digit < 0 || digit > 9 then
    failwith "Digit must be 0-9";
  let font_data = digit_font.(digit) in
  for i = 0 to 2 do
    if start_col + i < 32 then
      buffer.(start_col + i) <- font_data.(i)
  done

(** Draw colon separator
    @param buffer Display buffer
    @param start_col Starting column
*)
let draw_colon buffer start_col =
  if start_col < 32 then
    buffer.(start_col) <- colon.(0)

(** Format and display time on LED matrix
    @param display MAX7219 device handle
    @param hours Hours (0-23)
    @param minutes Minutes (0-59)
    @param seconds Seconds (0-59)
*)
let display_time display hours minutes seconds =
  let buffer = Array.make 32 0 in

  (* Format: HH:MM:SS with 3-column digits, 1 column gaps, 1-column colons
     6 digits × 3 = 18, 6 gaps = 6, 2 colons × 1 = 2, total = 26 columns
     Center with (32-26)/2 = 3 columns padding *)
  let start = 3 in

  (* Hours (HH) *)
  draw_digit buffer start (hours / 10);
  draw_digit buffer (start + 4) (hours mod 10);

  (* Colon *)
  draw_colon buffer (start + 8);

  (* Minutes (MM) *)
  draw_digit buffer (start + 10) (minutes / 10);
  draw_digit buffer (start + 14) (minutes mod 10);

  (* Colon *)
  draw_colon buffer (start + 18);

  (* Seconds (SS) *)
  draw_digit buffer (start + 20) (seconds / 10);
  draw_digit buffer (start + 24) (seconds mod 10);

  (* Convert buffer to device format and update displays *)
  let devices = buffer_to_devices buffer in
  Array.iteri (fun device_idx rows ->
    Max7219.set_device display device_idx rows
  ) devices

let () =
  Printf.printf "Digital Clock Display\n";
  Printf.printf "=====================\n";
  Printf.printf "Press Ctrl+C to exit\n\n";

  try
    (* Initialize hardware *)
    Printf.printf "Initializing display...\n%!";
    let display = Max7219.init "/dev/spidev0.0" 4 in
    Max7219.set_intensity display 1;  (* Very low brightness *)

    Printf.printf "Opening RTC...\n%!";
    let rtc = Ds3231.open_device 1 in

    Printf.printf "Starting clock display (HH:MM:SS)...\n\n%!";

    (* Main loop - wait for second changes *)
    let rec update_loop last_second =
      let dt = Ds3231.read_datetime rtc in
      let current_second = dt.Ds3231.seconds in

      (* Only update display when second actually changes *)
      let new_last_second =
        if current_second <> last_second then begin
          (* Display the time *)
          display_time display dt.Ds3231.hours dt.Ds3231.minutes dt.Ds3231.seconds;

          (* Print to console too *)
          Printf.printf "\r%s" (Ds3231.datetime_to_string dt);
          flush stdout;
          current_second
        end else
          last_second
      in

      (* Poll quickly to catch second changes *)
      Unix.sleepf 0.1;
      update_loop new_last_second
    in
    update_loop (-1)

  with
  | Sys.Break ->
      Printf.printf "\n\nShutting down...\n%!";
      exit 0
  | Max7219.MAX7219_Error msg ->
      Printf.eprintf "\nMAX7219 Error: %s\n" msg;
      exit 1
  | Ds3231.DS3231_Error msg ->
      Printf.eprintf "\nDS3231 Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "\nError: %s\n" (Printexc.to_string e);
      exit 1
