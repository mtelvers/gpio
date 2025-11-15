(** MAX7219 LED Matrix test using library driver *)

let () =
  Printf.printf "MAX7219 LED Matrix Test\n";
  Printf.printf "=======================\n\n";

  try
    (* Initialize 4 daisy-chained displays *)
    Printf.printf "Initializing 4 displays...\n%!";
    let display = Max7219.init "/dev/spidev0.0" 4 in
    Printf.printf "Initialized!\n\n";

    (* Test 1: Individual row scanning *)
    Printf.printf "Test 1: Row scanning...\n%!";
    for row = 0 to 7 do
      Printf.printf "  Row %d\n%!" row;
      for device = 0 to 3 do
        Max7219.set_row display device row 0xFF;
      done;
      Unix.sleepf 0.2;
      for device = 0 to 3 do
        Max7219.set_row display device row 0x00;
      done;
    done;
    Unix.sleep 1;

    (* Test 2: Addressing individual displays *)
    Printf.printf "\nTest 2: Individual display control...\n%!";
    Max7219.clear_all display;
    Unix.sleepf 0.5;

    for device = 0 to 3 do
      Printf.printf "  Display %d\n%!" device;
      (* Draw a vertical line *)
      for row = 0 to 7 do
        Max7219.set_row display device row 0x80;
      done;
      Unix.sleep 1;
      Max7219.clear_device display device;
    done;

    (* Test 3: Pixel-level control *)
    Printf.printf "\nTest 3: Pixel drawing...\n%!";
    Max7219.clear_all display;
    Unix.sleepf 0.5;

    (* Draw diagonal lines on each display *)
    for device = 0 to 3 do
      for i = 0 to 7 do
        Max7219.set_pixel display device i i true;
        Max7219.set_pixel display device i (7-i) true;
      done;
    done;
    Unix.sleep 2;

    (* Test 4: Brightness control *)
    Printf.printf "\nTest 4: Brightness fading...\n%!";
    for intensity = 0 to 15 do
      Printf.printf "  Intensity: %d/15\n%!" intensity;
      Max7219.set_intensity display intensity;
      Unix.sleepf 0.2;
    done;
    for intensity = 15 downto 0 do
      Max7219.set_intensity display intensity;
      Unix.sleepf 0.2;
    done;
    Max7219.set_intensity display 2;  (* Reset to low *)
    Unix.sleep 1;

    (* Test 5: Checkerboard pattern *)
    Printf.printf "\nTest 5: Checkerboard pattern...\n%!";
    Max7219.clear_all display;
    for device = 0 to 3 do
      for row = 0 to 7 do
        let pattern = if row mod 2 = 0 then 0xAA else 0x55 in
        Max7219.set_row display device row pattern;
      done;
    done;
    Unix.sleep 2;

    (* Test 6: Scrolling pattern *)
    Printf.printf "\nTest 6: Scrolling pattern...\n%!";
    Max7219.clear_all display;

    (* Create a simple arrow pattern *)
    let arrow = [|
      [|0x00; 0x00; 0x18; 0x3C; 0x7E; 0xFF; 0x00; 0x00|];  (* Column 0 *)
      [|0x00; 0x00; 0x18; 0x3C; 0x7E; 0xFF; 0x00; 0x00|];
      [|0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00|];
      [|0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00|];
      [|0xFF; 0x7E; 0x3C; 0x18; 0x00; 0x00; 0x00; 0x00|];  (* Column 4 *)
      [|0xFF; 0x7E; 0x3C; 0x18; 0x00; 0x00; 0x00; 0x00|];
      [|0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00|];
      [|0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00; 0x00|];
    |] in

    Max7219.scroll_pattern display arrow 0.05;

    (* Test 7: Test mode *)
    Printf.printf "\nTest 7: Display test mode (all LEDs on)...\n%!";
    Max7219.set_test_mode display true;
    Unix.sleep 1;
    Max7219.set_test_mode display false;
    Unix.sleep 1;

    (* Cleanup *)
    Printf.printf "\nCleaning up...\n%!";
    Max7219.close display;
    Printf.printf "Done!\n%!"

  with
  | Max7219.MAX7219_Error msg ->
      Printf.eprintf "MAX7219 Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
