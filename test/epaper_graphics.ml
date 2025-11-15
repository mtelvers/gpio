(** ePaper graphics demo - shapes, lines, and text *)

let () =
  Printf.printf "ePaper Graphics Demo\n";
  Printf.printf "====================\n\n";

  try
    (* Initialize display *)
    Printf.printf "Initializing display...\n%!";
    let display = Epaper.init () in
    Epd2in13_v4.init display;

    (* Create framebuffer *)
    let fb = Framebuffer.create Epd2in13_v4.width Epd2in13_v4.height 0xFF in

    (* Test 1: Text *)
    Printf.printf "Test 1: Drawing text...\n%!";
    Framebuffer.clear fb 0xFF;
    let _ = Font.draw_string fb 10 10 "Hello, ePaper!" true in
    let _ = Font.draw_string fb 10 25 "OCaml Graphics" true in
    let _ = Font.draw_string fb 10 40 "Library Demo" true in
    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 3;

    (* Test 2: Lines *)
    Printf.printf "Test 2: Drawing lines...\n%!";
    Framebuffer.clear fb 0xFF;
    Framebuffer.draw_line fb 10 10 110 10 true;
    Framebuffer.draw_line fb 10 10 10 100 true;
    Framebuffer.draw_line fb 10 10 110 100 true;
    Framebuffer.draw_line fb 110 10 10 100 true;
    let _ = Font.draw_string fb 25 110 "Lines" true in
    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 3;

    (* Test 3: Rectangles *)
    Printf.printf "Test 3: Drawing rectangles...\n%!";
    Framebuffer.clear fb 0xFF;
    Framebuffer.draw_rect fb 10 10 50 40 true;
    Framebuffer.draw_filled_rect fb 70 10 50 40 true;
    let _ = Font.draw_string fb 15 60 "Rectangles" true in
    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 3;

    (* Test 4: Circles *)
    Printf.printf "Test 4: Drawing circles...\n%!";
    Framebuffer.clear fb 0xFF;
    Framebuffer.draw_circle fb 35 35 25 true;
    Framebuffer.draw_filled_circle fb 95 35 25 true;
    let _ = Font.draw_string fb 20 70 "Circles" true in
    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 3;

    (* Test 5: Complex scene *)
    Printf.printf "Test 5: Complex scene...\n%!";
    Framebuffer.clear fb 0xFF;

    (* Border *)
    Framebuffer.draw_rect fb 0 0 Epd2in13_v4.width Epd2in13_v4.height true;

    (* Title *)
    let _ = Font.draw_string fb 15 5 "Graphics Test" true in

    (* House *)
    Framebuffer.draw_filled_rect fb 20 80 40 50 true;  (* House body *)
    Framebuffer.draw_line fb 20 80 40 60 true;  (* Roof left *)
    Framebuffer.draw_line fb 60 80 40 60 true;  (* Roof right *)
    Framebuffer.draw_rect fb 30 100 15 20 false;  (* Door *)
    Framebuffer.draw_filled_rect fb 50 95 8 8 false;  (* Window *)

    (* Sun *)
    Framebuffer.draw_filled_circle fb 95 30 10 true;

    (* Ground line *)
    Framebuffer.draw_line fb 0 130 Epd2in13_v4.width 130 true;

    (* Caption *)
    let _ = Font.draw_string fb 20 140 "A Simple House" true in

    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 5;

    (* Test 6: Clock face *)
    Printf.printf "Test 6: Clock face...\n%!";
    Framebuffer.clear fb 0xFF;

    let center_x = 61 in
    let center_y = 75 in
    let radius = 50 in

    (* Clock circle *)
    Framebuffer.draw_circle fb center_x center_y radius true;

    (* Hour marks *)
    for i = 0 to 11 do
      let angle = float_of_int i *. 3.14159 /. 6.0 -. 3.14159 /. 2.0 in
      let x1 = center_x + int_of_float (float_of_int (radius - 5) *. cos angle) in
      let y1 = center_y + int_of_float (float_of_int (radius - 5) *. sin angle) in
      let x2 = center_x + int_of_float (float_of_int (radius - 10) *. cos angle) in
      let y2 = center_y + int_of_float (float_of_int (radius - 10) *. sin angle) in
      Framebuffer.draw_line fb x1 y1 x2 y2 true
    done;

    (* Hour hand (3 o'clock) *)
    let hour_angle = 0.0 in
    let hour_x = center_x + int_of_float (25.0 *. cos hour_angle) in
    let hour_y = center_y + int_of_float (25.0 *. sin hour_angle) in
    Framebuffer.draw_line fb center_x center_y hour_x hour_y true;

    (* Minute hand (12 o'clock) *)
    let min_angle = -.3.14159 /. 2.0 in
    let min_x = center_x + int_of_float (35.0 *. cos min_angle) in
    let min_y = center_y + int_of_float (35.0 *. sin min_angle) in
    Framebuffer.draw_line fb center_x center_y min_x min_y true;

    (* Center dot *)
    Framebuffer.draw_filled_circle fb center_x center_y 3 true;

    (* Title *)
    let _ = Font.draw_string fb 30 5 "Clock Demo" true in

    Epd2in13_v4.display display (Framebuffer.to_list fb);
    Unix.sleep 5;

    (* Final: Clear *)
    Printf.printf "\nClearing display...\n%!";
    Epd2in13_v4.clear display 0xFF;

    (* Cleanup *)
    Printf.printf "Cleaning up...\n%!";
    Epd2in13_v4.sleep display;
    Epaper.close display;

    Printf.printf "\nGraphics demo complete!\n"

  with
  | Epaper.EPaper_Error msg ->
      Printf.eprintf "ePaper Error: %s\n" msg;
      exit 1
  | Framebuffer.Framebuffer_Error msg ->
      Printf.eprintf "Graphics Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
