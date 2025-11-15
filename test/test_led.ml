(** Test LED with gpio_cdev_v2 - raw byte approach *)

let () =
  Printf.printf "GPIO LED Test - GPIO17 (character device API)\n";
  Printf.printf "===============================================\n\n";

  try
    (* Open GPIO chip *)
    Printf.printf "Opening GPIO chip...\n%!";
    let chip = Gpio.open_chip () in

    (* Setup GPIO17 as output *)
    Printf.printf "Setting up GPIO17 as output...\n%!";
    let led = Gpio.setup_output chip 17 in

    Printf.printf "Blinking LED 3 times...\n%!";
    for i = 1 to 3 do
      Printf.printf "  %d: LED ON\n%!" i;
      Gpio.write led true;
      Unix.sleep 1;

      Printf.printf "  %d: LED OFF\n%!" i;
      Gpio.write led false;
      Unix.sleep 1;
    done;

    Printf.printf "\nCleaning up...\n%!";
    Gpio.cleanup [led];
    Gpio.close_chip chip;
    Printf.printf "Done!\n%!"

  with
  | Gpio.GPIO_Error msg ->
      Printf.eprintf "GPIO Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
