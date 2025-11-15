(** DS3231 Real-Time Clock driver *)

exception DS3231_Error of string

(** DS3231 register addresses *)
let reg_seconds    = 0x00
let reg_minutes    = 0x01
let reg_hours      = 0x02
let reg_day        = 0x03
let reg_date       = 0x04
let reg_month      = 0x05
let reg_year       = 0x06
let reg_control    = 0x0E
let reg_status     = 0x0F
let reg_temp_msb   = 0x11
let reg_temp_lsb   = 0x12

(** Device address *)
let device_address = 0x68

type device = {
  fd: Unix.file_descr;
}

type datetime = {
  year: int;        (* 2000-2099 *)
  month: int;       (* 1-12 *)
  date: int;        (* 1-31 *)
  day: int;         (* 1=Monday, 7=Sunday *)
  hours: int;       (* 0-23 *)
  minutes: int;     (* 0-59 *)
  seconds: int;     (* 0-59 *)
}

(** Convert BCD to decimal *)
let bcd_to_dec bcd =
  ((bcd lsr 4) * 10) + (bcd land 0x0F)

(** Convert decimal to BCD *)
let dec_to_bcd dec =
  ((dec / 10) lsl 4) lor (dec mod 10)

(** Open DS3231 device
    @param bus I2C bus number (typically 1 on Raspberry Pi)
*)
let open_device bus =
  try
    let fd = I2c.open_device bus in
    I2c.set_slave_address fd device_address;
    { fd }
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Read the current date and time
    @param dev Device handle
    @return datetime record
*)
let read_datetime dev =
  try
    (* Read all time registers at once (0x00-0x06) *)
    let data = I2c.read_register_bytes dev.fd reg_seconds 7 in

    let seconds = bcd_to_dec (List.nth data 0 land 0x7F) in
    let minutes = bcd_to_dec (List.nth data 1 land 0x7F) in
    let hours_raw = List.nth data 2 in
    let hours =
      if (hours_raw land 0x40) <> 0 then
        (* 12-hour mode *)
        let h = bcd_to_dec (hours_raw land 0x1F) in
        if (hours_raw land 0x20) <> 0 then (* PM *)
          if h = 12 then h else h + 12
        else (* AM *)
          if h = 12 then 0 else h
      else
        (* 24-hour mode *)
        bcd_to_dec (hours_raw land 0x3F)
    in
    let day = List.nth data 3 land 0x07 in
    let date = bcd_to_dec (List.nth data 4 land 0x3F) in
    let month_raw = List.nth data 5 in
    let month = bcd_to_dec (month_raw land 0x1F) in
    let century = if (month_raw land 0x80) <> 0 then 2100 else 2000 in
    let year = century + bcd_to_dec (List.nth data 6) in

    { year; month; date; day; hours; minutes; seconds }
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Set the date and time
    @param dev Device handle
    @param dt datetime record
*)
let write_datetime dev dt =
  if dt.year < 2000 || dt.year > 2099 then
    raise (DS3231_Error "Year must be 2000-2099");
  if dt.month < 1 || dt.month > 12 then
    raise (DS3231_Error "Month must be 1-12");
  if dt.date < 1 || dt.date > 31 then
    raise (DS3231_Error "Date must be 1-31");
  if dt.day < 1 || dt.day > 7 then
    raise (DS3231_Error "Day must be 1-7");
  if dt.hours < 0 || dt.hours > 23 then
    raise (DS3231_Error "Hours must be 0-23");
  if dt.minutes < 0 || dt.minutes > 59 then
    raise (DS3231_Error "Minutes must be 0-59");
  if dt.seconds < 0 || dt.seconds > 59 then
    raise (DS3231_Error "Seconds must be 0-59");

  try
    let year_in_century = dt.year mod 100 in
    let century_bit = if dt.year >= 2100 then 0x80 else 0 in

    (* Write all time registers at once *)
    I2c.write_bytes dev.fd [
      reg_seconds;
      dec_to_bcd dt.seconds;
      dec_to_bcd dt.minutes;
      dec_to_bcd dt.hours;  (* 24-hour mode *)
      dt.day;
      dec_to_bcd dt.date;
      dec_to_bcd dt.month lor century_bit;
      dec_to_bcd year_in_century;
    ]
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Read temperature from DS3231
    @param dev Device handle
    @return Temperature in degrees Celsius
*)
let read_temperature dev =
  try
    let data = I2c.read_register_bytes dev.fd reg_temp_msb 2 in
    let msb = List.nth data 0 in
    let lsb = List.nth data 1 in

    (* Temperature is 10-bit, signed, in 0.25°C resolution *)
    let temp_raw = (msb lsl 2) lor (lsb lsr 6) in
    let temp =
      if (msb land 0x80) <> 0 then
        (* Negative temperature *)
        float_of_int (temp_raw - 1024)
      else
        float_of_int temp_raw
    in
    temp *. 0.25
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Enable or disable the oscillator
    @param dev Device handle
    @param enable true to enable, false to disable
*)
let set_oscillator dev enable =
  try
    let control = I2c.read_register dev.fd reg_control in
    let new_control =
      if enable then
        control land (lnot 0x80)  (* Clear EOSC bit *)
      else
        control lor 0x80  (* Set EOSC bit *)
    in
    I2c.write_register dev.fd reg_control new_control
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Check if oscillator has stopped
    @param dev Device handle
    @return true if oscillator has stopped
*)
let oscillator_stopped dev =
  try
    let status = I2c.read_register dev.fd reg_status in
    (status land 0x80) <> 0  (* OSF bit *)
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Clear the oscillator stopped flag
    @param dev Device handle
*)
let clear_oscillator_flag dev =
  try
    let status = I2c.read_register dev.fd reg_status in
    let new_status = status land (lnot 0x80) in  (* Clear OSF bit *)
    I2c.write_register dev.fd reg_status new_status
  with I2c.I2C_Error msg ->
    raise (DS3231_Error msg)

(** Format datetime as string *)
let datetime_to_string dt =
  let day_names = [|""; "Mon"; "Tue"; "Wed"; "Thu"; "Fri"; "Sat"; "Sun"|] in
  Printf.sprintf "%04d-%02d-%02d %s %02d:%02d:%02d"
    dt.year dt.month dt.date
    day_names.(dt.day)
    dt.hours dt.minutes dt.seconds

(** Close the device *)
let close_device dev =
  I2c.close_device dev.fd
