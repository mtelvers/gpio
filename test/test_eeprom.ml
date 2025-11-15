(** AT24C32 EEPROM test program *)

let () =
  Printf.printf "AT24C32 EEPROM Test\n";
  Printf.printf "===================\n\n";

  try
    (* Open EEPROM at address 0x57 (A0=A1=A2=high) *)
    let eeprom = At24c32.open_device 1 0x57 in

    (* Test 1: Write and read a single byte *)
    Printf.printf "Test 1: Single byte read/write\n";
    Printf.printf "  Writing 0xAB to address 0x100...\n";
    At24c32.write_byte eeprom 0x100 0xAB;
    Printf.printf "  Reading back from address 0x100...\n";
    let value = At24c32.read_byte eeprom 0x100 in
    Printf.printf "  Read: 0x%02X %s\n\n" value
      (if value = 0xAB then "✓ PASS" else "✗ FAIL");

    (* Test 2: Write and read a string *)
    Printf.printf "Test 2: String read/write\n";
    let test_string = "Hello, EEPROM!" in
    Printf.printf "  Writing \"%s\" to address 0x200...\n" test_string;
    At24c32.write_string eeprom 0x200 test_string;
    Printf.printf "  Reading back from address 0x200...\n";
    let read_string = At24c32.read_string eeprom 0x200 64 in
    Printf.printf "  Read: \"%s\" %s\n\n" read_string
      (if read_string = test_string then "✓ PASS" else "✗ FAIL");

    (* Test 3: Write and read multiple bytes *)
    Printf.printf "Test 3: Multi-byte read/write\n";
    let test_data = [0x01; 0x02; 0x03; 0x04; 0x05; 0x06; 0x07; 0x08] in
    Printf.printf "  Writing 8 bytes to address 0x300...\n";
    At24c32.write_bytes eeprom 0x300 test_data;
    Printf.printf "  Reading back from address 0x300...\n";
    let read_data = At24c32.read_bytes eeprom 0x300 8 in
    Printf.printf "  Read: [%s] %s\n\n"
      (String.concat "; " (List.map (Printf.sprintf "0x%02X") read_data))
      (if read_data = test_data then "✓ PASS" else "✗ FAIL");

    (* Test 4: Page boundary crossing *)
    Printf.printf "Test 4: Page boundary crossing (32-byte pages)\n";
    let large_data = List.init 64 (fun i -> i land 0xFF) in
    Printf.printf "  Writing 64 bytes across page boundary at 0x10...\n";
    At24c32.write_bytes eeprom 0x10 large_data;
    Printf.printf "  Reading back...\n";
    let read_large = At24c32.read_bytes eeprom 0x10 64 in
    Printf.printf "  Read %d bytes %s\n\n" (List.length read_large)
      (if read_large = large_data then "✓ PASS" else "✗ FAIL");

    At24c32.close_device eeprom;
    Printf.printf "All tests completed!\n"

  with
  | At24c32.AT24C32_Error msg ->
      Printf.eprintf "EEPROM Error: %s\n" msg;
      exit 1
  | e ->
      Printf.eprintf "Error: %s\n" (Printexc.to_string e);
      exit 1
