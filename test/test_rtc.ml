(** DS3231 Real-Time Clock test program *)

let () =
  Printf.printf "DS3231 Real-Time Clock Test\n";
  Printf.printf "===========================\n\n";

  try
    (* Open RTC *)
    let rtc = Ds3231.open_device 1 in

    (* Check if oscillator has stopped *)
    if Ds3231.oscillator_stopped rtc then begin
      Printf.printf "Warning: Oscillator has stopped. Clearing flag...\n";
      Ds3231.clear_oscillator_flag rtc;
      Printf.printf "You should set the time.\n\n"
    end;

    (* Read current temperature *)
    Printf.printf "Temperature: %.2f°C\n\n" (Ds3231.read_temperature rtc);

    (* Check for command line arguments *)
    if Array.length Sys.argv > 1 && Sys.argv.(1) = "set" then begin
      (* Set the time using current system time *)
      let tm = Unix.localtime (Unix.time ()) in
      let dt = Ds3231.{
        year = 1900 + tm.Unix.tm_year;
        month = tm.Unix.tm_mon + 1;
        date = tm.Unix.tm_mday;
        day = if tm.Unix.tm_wday = 0 then 7 else tm.Unix.tm_wday;
        hours = tm.Unix.tm_hour;
        minutes = tm.Unix.tm_min;
        seconds = tm.Unix.tm_sec;
      } in
      Printf.printf "Setting RTC to system time...\n";
      Printf.printf "  %s\n\n" (Ds3231.datetime_to_string dt);
      Ds3231.write_datetime rtc dt
    end;

    (* Read and display current time *)
    Printf.printf "Reading RTC time:\n";
    for i = 1 to 5 do
      let dt = Ds3231.read_datetime rtc in
      Printf.printf "  %s\n" (Ds3231.datetime_to_string dt);
      if i < 5 then Unix.sleep 1
    done;

    Printf.printf "\nUsage:\n";
    Printf.printf "  %s         - Display current RTC time\n" Sys.argv.(0);
    Printf.printf "  %s set     - Set RTC to current system time\n" Sys.argv.(0);

    Ds3231.close_device rtc

  with
  | Ds3231.DS3231_Error msg ->
      Printf.eprintf "RTC Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
