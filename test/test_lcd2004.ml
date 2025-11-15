(** LCD 2004A test program *)

(* Custom character bitmaps *)
let heart = [|
  0b00000; 0b01010; 0b11111; 0b11111;
  0b01110; 0b00100; 0b00000; 0b00000
|]

let smiley = [|
  0b00000; 0b01010; 0b01010; 0b00000;
  0b10001; 0b01110; 0b00000; 0b00000
|]

let bell = [|
  0b00100; 0b01110; 0b01110; 0b01110;
  0b11111; 0b00000; 0b00100; 0b00000
|]

let test_welcome lcd =
  Printf.printf "Test 1: Welcome message\n%!";
  let lines = [
    "  LCD 2004A Test    ";
    "   20x4 Display     ";
    "   OCaml Driver     ";
    "  Address: 0x27     "
  ] in
  List.iteri (fun row text -> Lcd2004.print_at lcd row 0 text) lines;
  Unix.sleep 3

let test_positioning lcd =
  Printf.printf "Test 2: Character positioning\n%!";
  Lcd2004.clear lcd;
  let rows = ["Row 0: Top"; "Row 1: Second"; "Row 2: Third"; "Row 3: Bottom"] in
  List.iteri (fun row text -> Lcd2004.print_at lcd row 0 text) rows;
  Unix.sleep 3

let test_scrolling lcd =
  Printf.printf "Test 3: Hardware scrolling\n%!";
  Lcd2004.clear lcd;
  Lcd2004.print_at lcd 1 0 "  Hardware Scroll:";
  Lcd2004.print_at lcd 2 0 "    <<< Watch >>>   ";

  let scroll times scroll_fn =
    List.init times (fun _ -> ()) |> List.iter (fun () ->
      Unix.sleepf 0.3;
      scroll_fn lcd
    )
  in
  scroll 10 Lcd2004.scroll_left;
  scroll 10 Lcd2004.scroll_right;
  Unix.sleep 1

let test_backlight lcd =
  Printf.printf "Test 4: Backlight control\n%!";
  Lcd2004.clear lcd;
  Lcd2004.print_at lcd 1 0 "   Backlight Test";
  Unix.sleep 1;

  let rec blink lcd count =
    if count > 0 then begin
      Printf.printf "  Backlight off\n%!";
      let lcd = Lcd2004.set_backlight lcd false in
      Unix.sleep 1;
      Printf.printf "  Backlight on\n%!";
      let lcd = Lcd2004.set_backlight lcd true in
      Unix.sleep 1;
      blink lcd (count - 1)
    end
  in
  blink lcd 3

let test_custom_chars lcd =
  Printf.printf "Test 5: Custom characters\n%!";

  let chars = [(0, heart); (1, smiley); (2, bell)] in
  List.iter (fun (loc, bitmap) -> Lcd2004.create_char lcd loc bitmap) chars;

  Lcd2004.clear lcd;
  Lcd2004.print_at lcd 1 0 " Custom Characters:";
  Lcd2004.set_cursor lcd 2 6;

  chars |> List.iter (fun (loc, _) ->
    Lcd2004.write_custom_char lcd loc;
    Lcd2004.print lcd " "
  );
  Unix.sleep 3

let format_time tm =
  Printf.sprintf "     %02d:%02d:%02d"
    tm.Unix.tm_hour tm.Unix.tm_min tm.Unix.tm_sec

let format_date tm =
  Printf.sprintf "    %04d-%02d-%02d"
    (tm.Unix.tm_year + 1900) (tm.Unix.tm_mon + 1) tm.Unix.tm_mday

let test_clock lcd =
  Printf.printf "Test 6: Clock display (5 seconds)\n%!";
  Lcd2004.clear lcd;
  Lcd2004.print_at lcd 0 0 "    Current Time";

  List.init 5 (fun _ -> ()) |> List.iter (fun () ->
    let tm = Unix.(localtime (time ())) in
    Lcd2004.print_at lcd 1 0 (format_time tm);
    Lcd2004.print_at lcd 2 0 (format_date tm);
    Unix.sleep 1
  )

let run_tests lcd =
  test_welcome lcd;
  test_positioning lcd;
  test_scrolling lcd;
  test_backlight lcd;
  test_custom_chars lcd;
  test_clock lcd;

  Printf.printf "Test complete!\n%!";
  Lcd2004.clear lcd;
  Lcd2004.print_at lcd 1 0 "   Test Complete!";
  Lcd2004.print_at lcd 2 0 "   OCaml Rocks!";
  Unix.sleep 2;
  Lcd2004.clear lcd

let () =
  Printf.printf "LCD 2004A I2C Test\n";
  Printf.printf "==================\n\n";

  try
    Printf.printf "Initializing LCD at 0x27...\n%!";
    let lcd = Lcd2004.init ~address:0x27 () in
    run_tests lcd;
    Lcd2004.close lcd;
    Printf.printf "\nAll tests passed!\n"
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
