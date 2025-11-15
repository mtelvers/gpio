(** 7-segment style clock showing HH:MM continuously *)

let () =
  Printf.printf "7-Segment Clock\n";
  Printf.printf "===============\n\n";
  Printf.printf "Displays time in HH:MM format\n";
  Printf.printf "Press Ctrl+C to exit\n\n";

  try
    let lcd = Lcd2004.init ~address:0x27 () in
    Lcd2004.clear lcd;

    (* Initialize segment building blocks *)
    Lcd_seven_segment.init_segments lcd;

    (* Main loop - update every second, toggling colon *)
    let rec loop colon_visible =
      let tm = Unix.(localtime (time ())) in
      Lcd_seven_segment.display_time lcd tm.Unix.tm_hour tm.Unix.tm_min colon_visible;
      Unix.sleep 1;
      loop (not colon_visible)
    in
    loop true

  with
  | Lcd2004.LCD_Error msg ->
      Printf.eprintf "LCD Error: %s\n" msg;
      exit 1
  | I2c.I2C_Error msg ->
      Printf.eprintf "I2C Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
