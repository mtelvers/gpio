(** Framebuffer graphics library for 1-bit monochrome displays *)

type t = {
  width: int;
  height: int;
  line_width_bytes: int;
  data: int array;  (* Byte array for framebuffer *)
  rotation: int;  (* Rotation in degrees: 0, 90, 180, 270 *)
}

exception Framebuffer_Error of string

(** Create a new framebuffer
    @param width Display width in pixels (in your drawing orientation)
    @param height Display height in pixels (in your drawing orientation)
    @param color Initial color (0x00 for black, 0xFF for white)
    @param rotation Optional rotation (0, 90, 180, 270 degrees), default 0
    @return Framebuffer
*)
let create ?(rotation=0) width height color =
  if width <= 0 || height <= 0 then
    raise (Framebuffer_Error "Invalid dimensions");
  if rotation <> 0 && rotation <> 90 && rotation <> 180 && rotation <> 270 then
    raise (Framebuffer_Error "Rotation must be 0, 90, 180, or 270 degrees");
  let line_width_bytes = (width + 7) / 8 in
  let data = Array.make (line_width_bytes * height) color in
  { width; height; line_width_bytes; data; rotation }

(** Get framebuffer data as list (for sending to display) *)
let to_list fb = Array.to_list fb.data

(** Clear framebuffer to specified color *)
let clear fb color =
  Array.fill fb.data 0 (Array.length fb.data) color

(** Set a pixel
    @param fb Framebuffer
    @param x X coordinate (0 = left)
    @param y Y coordinate (0 = top)
    @param on true for black, false for white
*)
let set_pixel fb x y on =
  if x < 0 || x >= fb.width || y < 0 || y >= fb.height then
    ()  (* Silently ignore out-of-bounds *)
  else
    let byte_index = y * fb.line_width_bytes + (x / 8) in
    let bit_index = 7 - (x mod 8) in  (* MSB first *)
    let current = fb.data.(byte_index) in
    fb.data.(byte_index) <-
      if on then
        current land (lnot (1 lsl bit_index))  (* Set bit to 0 for black *)
      else
        current lor (1 lsl bit_index)  (* Set bit to 1 for white *)

(** Get a pixel value *)
let get_pixel fb x y =
  if x < 0 || x >= fb.width || y < 0 || y >= fb.height then
    false
  else
    let byte_index = y * fb.line_width_bytes + (x / 8) in
    let bit_index = 7 - (x mod 8) in
    let current = fb.data.(byte_index) in
    ((current lsr bit_index) land 1) = 0  (* 0 = black/on, 1 = white/off *)

(** Rotate framebuffer and return as list
    Creates a new rotated buffer according to fb.rotation
    @param fb Framebuffer to rotate
    @return List of bytes for rotated buffer
*)
let to_list_rotated fb =
  if fb.rotation = 0 then
    to_list fb
  else
    (* Determine rotated dimensions *)
    let (rot_width, rot_height) = match fb.rotation with
      | 90 | 270 -> (fb.height, fb.width)
      | 180 -> (fb.width, fb.height)
      | _ -> raise (Framebuffer_Error "Invalid rotation")
    in
    let rot_line_width_bytes = (rot_width + 7) / 8 in
    let rot_data = Array.make (rot_line_width_bytes * rot_height) 0xFF in

    (* Create rotated framebuffer structure for pixel setting *)
    let rot_fb = {
      width = rot_width;
      height = rot_height;
      line_width_bytes = rot_line_width_bytes;
      data = rot_data;
      rotation = 0;
    } in

    (* Copy each pixel from source to rotated position *)
    for y = 0 to fb.height - 1 do
      for x = 0 to fb.width - 1 do
        let pixel = get_pixel fb x y in
        let (rot_x, rot_y) = match fb.rotation with
          | 90  -> (fb.height - 1 - y, x)
          | 180 -> (fb.width - 1 - x, fb.height - 1 - y)
          | 270 -> (y, fb.width - 1 - x)
          | _ -> (x, y)
        in
        set_pixel rot_fb rot_x rot_y pixel
      done
    done;

    Array.to_list rot_fb.data

(** Get dimensions after rotation
    @param fb Framebuffer
    @return (width, height) after applying rotation
*)
let rotated_dimensions fb =
  match fb.rotation with
  | 90 | 270 -> (fb.height, fb.width)
  | _ -> (fb.width, fb.height)

(** Draw a horizontal line *)
let draw_hline fb x y width on =
  for i = 0 to width - 1 do
    set_pixel fb (x + i) y on
  done

(** Draw a vertical line *)
let draw_vline fb x y height on =
  for i = 0 to height - 1 do
    set_pixel fb x (y + i) on
  done

(** Draw a line using Bresenham's algorithm *)
let draw_line fb x0 y0 x1 y1 on =
  let dx = abs (x1 - x0) in
  let dy = abs (y1 - y0) in
  let sx = if x0 < x1 then 1 else -1 in
  let sy = if y0 < y1 then 1 else -1 in

  let rec loop x y err =
    set_pixel fb x y on;
    if x = x1 && y = y1 then ()
    else
      let e2 = 2 * err in
      let (x', err') =
        if e2 > -dy then (x + sx, err - dy)
        else (x, err)
      in
      let (y', err'') =
        if e2 < dx then (y + sy, err' + dx)
        else (y, err')
      in
      loop x' y' err''
  in
  loop x0 y0 (dx - dy)

(** Draw a rectangle outline *)
let draw_rect fb x y width height on =
  draw_hline fb x y width on;
  draw_hline fb x (y + height - 1) width on;
  draw_vline fb x y height on;
  draw_vline fb (x + width - 1) y height on

(** Draw a filled rectangle *)
let draw_filled_rect fb x y width height on =
  for row = y to y + height - 1 do
    draw_hline fb x row width on
  done

(** Draw a circle using midpoint algorithm *)
let draw_circle fb xc yc radius on =
  let plot_circle_points x y =
    set_pixel fb (xc + x) (yc + y) on;
    set_pixel fb (xc - x) (yc + y) on;
    set_pixel fb (xc + x) (yc - y) on;
    set_pixel fb (xc - x) (yc - y) on;
    set_pixel fb (xc + y) (yc + x) on;
    set_pixel fb (xc - y) (yc + x) on;
    set_pixel fb (xc + y) (yc - x) on;
    set_pixel fb (xc - y) (yc - x) on
  in

  let rec loop x y p =
    if x > y then ()
    else begin
      plot_circle_points x y;
      let p' = if p <= 0 then
        p + 2 * x + 3
      else
        p + 2 * (x - y) + 5
      in
      let y' = if p <= 0 then y else y - 1 in
      loop (x + 1) y' p'
    end
  in
  loop 0 radius (1 - radius)

(** Draw a filled circle *)
let draw_filled_circle fb xc yc radius on =
  for y = -radius to radius do
    let x = int_of_float (sqrt (float_of_int (radius * radius - y * y))) in
    draw_hline fb (xc - x) (yc + y) (2 * x + 1) on
  done

(** Draw a bitmap character
    @param fb Framebuffer
    @param x X position
    @param y Y position
    @param bitmap Array of bytes representing character (each byte is a column)
    @param width Character width
    @param height Character height
    @param on true for black, false for white
*)
let draw_bitmap fb x y bitmap width height on =
  for col = 0 to width - 1 do
    let byte = bitmap.(col) in
    for row = 0 to height - 1 do
      if (byte land (1 lsl row)) <> 0 then
        set_pixel fb (x + col) (y + row) on
    done
  done
