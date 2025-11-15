(** Example: Software PWM to dim an LED on GPIO 17 *)

(** Simple software PWM implementation *)
let pwm pin duty_cycle duration =
  let period = 0.02 in (* 20ms period = 50Hz *)
  let on_time = period *. duty_cycle in
  let off_time = period -. on_time in

  let start_time = Unix.gettimeofday () in
  let rec loop () =
    if Unix.gettimeofday () -. start_time < duration then begin
      if duty_cycle > 0.0 then begin
        Gpio.write pin true;
        if on_time > 0.0 then Unix.sleepf on_time;
      end;
      if duty_cycle < 1.0 then begin
        Gpio.write pin false;
        if off_time > 0.0 then Unix.sleepf off_time;
      end;
      loop ()
    end
  in
  loop ()

let () =
  Printf.printf "GPIO Software PWM Example\n";
  Printf.printf "Dimming LED on GPIO 17 (pin 11)\n";
  Printf.printf "Press Ctrl+C to stop\n%!";

  try
    (* Open GPIO chip *)
    let chip = Gpio.open_chip () in

    (* Setup GPIO 17 as output *)
    let led = Gpio.setup_output chip 17 in

    (* Fade in *)
    Printf.printf "Fading in...\n%!";
    for i = 0 to 10 do
      let duty = float_of_int i /. 10.0 in
      Printf.printf "Brightness: %d%%\n%!" (int_of_float (duty *. 100.0));
      pwm led duty 1.0;
    done;

    (* Fade out *)
    Printf.printf "Fading out...\n%!";
    for i = 10 downto 0 do
      let duty = float_of_int i /. 10.0 in
      Printf.printf "Brightness: %d%%\n%!" (int_of_float (duty *. 100.0));
      pwm led duty 1.0;
    done;

    (* Cleanup *)
    Gpio.write led false;
    Gpio.cleanup [led];
    Gpio.close_chip chip;
    Printf.printf "Done!\n"
  with
  | Gpio.GPIO_Error msg ->
      Printf.eprintf "GPIO Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
