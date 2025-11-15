(** Waveshare 2.13inch ePaper display test *)

let () =
  Printf.printf "Waveshare 2.13inch ePaper Display Test\n";
  Printf.printf "====================================\n\n";

  try
    Printf.printf "Initializing display...\n%!";
    let display = Epaper.init () in

    Printf.printf "Initializing 2.13\" V4 driver...\n%!";
    Epd2in13_v4.init display;

    Printf.printf "Display dimensions: %dx%d pixels\n\n" Epd2in13_v4.width Epd2in13_v4.height;

    (* Test 1: Clear to white *)
    Printf.printf "Test 1: Clearing display to white...\n%!";
    Epd2in13_v4.clear display 0xFF;
    Unix.sleep 2;

    (* Test 2: Clear to black *)
    Printf.printf "Test 2: Clearing display to black...\n%!";
    Epd2in13_v4.clear display 0x00;
    Unix.sleep 2;

    (* Test 3: Display test pattern *)
    Printf.printf "Test 3: Displaying test pattern...\n%!";
    let pattern = Epd2in13_v4.create_test_pattern () in
    Epd2in13_v4.display display pattern;
    Unix.sleep 2;

    (* Test 4: Create a simple checkerboard *)
    Printf.printf "Test 4: Displaying checkerboard pattern...\n%!";
    let checkerboard = List.init (Epd2in13_v4.line_width_bytes * Epd2in13_v4.height) (fun i ->
      let row = i / Epd2in13_v4.line_width_bytes in
      let col = i mod Epd2in13_v4.line_width_bytes in
      if (row / 10 + col) mod 2 = 0 then 0xAA else 0x55
    ) in
    Epd2in13_v4.display display checkerboard;
    Unix.sleep 2;

    (* Test 5: Fast refresh test *)
    Printf.printf "Test 5: Testing fast refresh mode...\n%!";
    Epd2in13_v4.init_fast display;

    for i = 0 to 4 do
      Printf.printf "  Fast refresh %d/5...\n%!" (i + 1);
      let pattern = if i mod 2 = 0 then 0xFF else 0x00 in
      let buffer = List.init (Epd2in13_v4.line_width_bytes * Epd2in13_v4.height) (fun _ -> pattern) in
      Epd2in13_v4.display_fast display buffer;
      Unix.sleepf 0.5;
    done;

    (* Final: Clear to white *)
    Printf.printf "\nFinal: Clearing display to white...\n%!";
    Epd2in13_v4.init display;  (* Reinit for normal mode *)
    Epd2in13_v4.clear display 0xFF;

    (* Sleep and cleanup *)
    Printf.printf "Putting display to sleep...\n%!";
    Epd2in13_v4.sleep display;

    Printf.printf "Cleaning up...\n%!";
    Epaper.close display;

    Printf.printf "\nAll tests completed successfully!\n"

  with
  | Epaper.EPaper_Error msg ->
      Printf.eprintf "ePaper Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
