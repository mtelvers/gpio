(** 7-segment style display using reusable building block custom characters

    Instead of defining whole digits, we create segment building blocks
    (horizontal bars, vertical bars, etc.) and compose digits from them.
    This allows displaying multiple digits simultaneously with only 8 custom chars.
*)

(* Custom character indices for segment building blocks *)
let horiz_top = 0         (* Horizontal line, top aligned (also used for middle) *)
let corner_lt = 1         (* Corner: left + top *)
let vert_left = 2         (* Vertical line, left aligned *)
let corner_lb = 3         (* Corner: left + bottom *)
let horiz_bottom = 4      (* Horizontal line, bottom aligned *)
let corner_rb = 5         (* Corner: right + bottom *)
let vert_right = 6        (* Vertical line, right aligned *)
let corner_rt = 7         (* Corner: right + top *)

(** Segment building block bitmaps *)
let segment_bitmaps = [|
  (* 0: Horizontal line top aligned *)
  [| 0b11111; 0b11111; 0b00000; 0b00000; 0b00000; 0b00000; 0b00000; 0b00000 |];

  (* 1: Corner (left + top) *)
  [| 0b11111; 0b11111; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000 |];

  (* 2: Vertical left aligned *)
  [| 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000 |];

  (* 3: Corner (left + bottom) *)
  [| 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11000; 0b11111; 0b11111 |];

  (* 4: Horizontal line bottom aligned *)
  [| 0b00000; 0b00000; 0b00000; 0b00000; 0b00000; 0b00000; 0b11111; 0b11111 |];

  (* 5: Corner (right + bottom) *)
  [| 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b11111; 0b11111 |];

  (* 6: Vertical right aligned *)
  [| 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011 |];

  (* 7: Corner (right + top) *)
  [| 0b11111; 0b11111; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011; 0b00011 |];
|]

(** 7-segment digit patterns using corner pieces
    Each digit is 3 columns wide × 4 rows tall
*)
let blank = -1 (* Placeholder for blank space, not a custom char *)

let digit_patterns = [|
  (* 0 - no middle segment *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| vert_left; blank; vert_right |];
     [| vert_left; blank; vert_right |];
     [| corner_lb; horiz_bottom; corner_rb |] |];

  (* 1 - right side only *)
  [| [| blank; blank; corner_rt |];
     [| blank; blank; vert_right |];
     [| blank; blank; vert_right |];
     [| blank; blank; vert_right |] |];

  (* 2 *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| blank; blank; vert_right |];
     [| corner_lt; horiz_top; horiz_top |];
     [| corner_lb; horiz_bottom; horiz_bottom |] |];

  (* 3 *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| blank; blank; vert_right |];
     [| blank; horiz_top; corner_rt |];
     [| corner_lb; horiz_bottom; corner_rb |] |];

  (* 4 *)
  [| [| vert_left; blank; vert_right |];
     [| corner_lb; horiz_bottom; corner_rb |];
     [| blank; blank; vert_right |];
     [| blank; blank; vert_right |] |];

  (* 5 *)
  [| [| corner_lt; horiz_top; horiz_top |];
     [| corner_lb; horiz_bottom; horiz_bottom |];
     [| blank; blank; vert_right |];
     [| corner_lb; horiz_bottom; corner_rb |] |];

  (* 6 *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| vert_left; blank; blank |];
     [| corner_lt; horiz_top; corner_rt |];
     [| corner_lb; horiz_bottom; corner_rb |] |];

  (* 7 *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| blank; blank; vert_right |];
     [| blank; blank; vert_right |];
     [| blank; blank; vert_right |] |];

  (* 8 - all segments *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| corner_lb; horiz_bottom; corner_rb |];
     [| vert_left; blank; vert_right |];
     [| corner_lb; horiz_bottom; corner_rb |] |];

  (* 9 *)
  [| [| corner_lt; horiz_top; corner_rt |];
     [| corner_lb; horiz_bottom; corner_rb |];
     [| blank; blank; vert_right |];
     [| corner_lb; horiz_bottom; corner_rb |] |];
|]

(** Initialize the segment building blocks as custom characters *)
let init_segments lcd =
  for i = 0 to 7 do
    Lcd2004.create_char lcd i segment_bitmaps.(i)
  done

(** Display a single digit at specified column position
    @param lcd LCD device
    @param col Starting column (0-19)
    @param digit Digit to display (0-9)
*)
let display_digit lcd col digit =
  let pattern = digit_patterns.(digit) in
  for row = 0 to 3 do
    Lcd2004.set_cursor lcd row col;
    for c = 0 to 2 do
      let ch = pattern.(row).(c) in
      if ch = blank then
        Lcd2004.print lcd " "
      else
        Lcd2004.write_custom_char lcd ch
    done
  done

(** Display a colon separator
    @param lcd LCD device
    @param col Column position
    @param visible Whether to show the colon (for flashing effect)
*)
let display_colon lcd col visible =
  let middle_dot = '\xA5' in  (* Character 0xA5: centered dot *)
  for row = 0 to 3 do
    Lcd2004.set_cursor lcd row col;
    if visible && (row = 1 || row = 2) then
      Lcd2004.print lcd (String.make 1 middle_dot)
    else
      Lcd2004.print lcd " "
  done

(** Display time in HH:MM format using 7-segment style
    Layout: "  H H : M M  " with spacers between digits, centered on 20-char display
    @param lcd LCD device
    @param hours Hour (0-23)
    @param minutes Minute (0-59)
    @param colon_visible Whether to show the colon (for flashing effect)
*)
let display_time lcd hours minutes colon_visible =
  let h1 = hours / 10 in
  let h2 = hours mod 10 in
  let m1 = minutes / 10 in
  let m2 = minutes mod 10 in

  (* Layout with spacers: 2 + 3(h1) + 1 + 3(h2) + 1(:) + 3(m1) + 1 + 3(m2) + 2 = 19 *)
  display_digit lcd 2 h1;   (* Col 2-4: first hour digit *)
  (* Spacer at col 5 *)
  display_digit lcd 6 h2;   (* Col 6-8: second hour digit *)
  display_colon lcd 9 colon_visible; (* Col 9: colon (flashing) *)
  display_digit lcd 10 m1;  (* Col 10-12: first minute digit *)
  (* Spacer at col 13 *)
  display_digit lcd 14 m2   (* Col 14-16: second minute digit *)
