(** Read a button and control an LED *)

let () =
  Printf.printf "GPIO Button and LED Example\n";
  Printf.printf "Button on GPIO 27 (pin 13)\n";
  Printf.printf "LED on GPIO 17 (pin 11)\n";
  Printf.printf "Press Ctrl+C to stop\n%!";

  try
    (* Open GPIO chip *)
    let chip = Gpio.open_chip () in

    (* Setup GPIO 27 as input (button) and GPIO 17 as output (LED) *)
    let button = Gpio.setup_input chip 27 () in
    let led = Gpio.setup_output chip 17 in

    (* Read button state and control LED for 30 seconds *)
    let start_time = Unix.time () in
    let rec loop () =
      let button_state = Gpio.read button in
      Gpio.write led button_state;

      let status = if button_state then "PRESSED (LED ON)" else "RELEASED (LED OFF)" in
      Printf.printf "\rButton: %s%!" status;

      Unix.sleepf 0.1;

      if Unix.time () -. start_time < 30.0 then
        loop ()
    in
    loop ();

    (* Cleanup *)
    Gpio.write led false;
    Gpio.cleanup [button; led];
    Gpio.close_chip chip;
    Printf.printf "\nDone!\n"
  with
  | Gpio.GPIO_Error msg ->
      Printf.eprintf "\nGPIO Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "\nError: %s\n" (Printexc.to_string e);
      exit 1
