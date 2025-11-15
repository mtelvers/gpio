(** I2C interface for Raspberry Pi using ctypes *)

exception I2C_Error of string

(** I2C ioctl constants - int32 for consistency *)
let i2c_slave = 0x0703l  (* Use this slave address *)
let i2c_rdwr  = 0x0707l  (* Combined R/W transfer *)

(** I2C message flags *)
let i2c_m_rd = 0x0001  (* Read data, from slave to master *)

(** Open an I2C device
    @param bus I2C bus number (typically 1 on Raspberry Pi)
    @return File descriptor for the I2C device
*)
let open_device bus =
  let device = Printf.sprintf "/dev/i2c-%d" bus in
  let fd = Unix.openfile device [Unix.O_RDWR] 0o666 in
  fd

(** Set the slave address for subsequent I/O
    @param fd File descriptor for the I2C device
    @param addr Slave device address (7-bit address)
*)
let set_slave_address fd addr =
  let fd_int = Ioctl.fd_to_int fd in
  try
    Ioctl.ioctl_value fd_int i2c_slave addr
  with Failure msg ->
    raise (I2C_Error (Printf.sprintf "Failed to set I2C slave address: %s" msg))

(** Write a single byte to the I2C device
    @param fd File descriptor for the I2C device
    @param value Byte value to write (0-255)
*)
let write_byte fd value =
  let buf = Bytes.make 1 (Char.chr value) in
  let written = Unix.write fd buf 0 1 in
  if written <> 1 then
    raise (I2C_Error "Failed to write byte")

(** Write multiple bytes to the I2C device
    @param fd File descriptor for the I2C device
    @param values List of byte values to write
*)
let write_bytes fd values =
  let len = List.length values in
  let buf = Bytes.create len in
  List.iteri (fun i v -> Bytes.set buf i (Char.chr v)) values;
  let written = Unix.write fd buf 0 len in
  if written <> len then
    raise (I2C_Error (Printf.sprintf "Failed to write %d bytes (wrote %d)" len written))

(** Read a single byte from the I2C device
    @param fd File descriptor for the I2C device
    @return Byte value read
*)
let read_byte fd =
  let buf = Bytes.create 1 in
  let read_count = Unix.read fd buf 0 1 in
  if read_count <> 1 then
    raise (I2C_Error "Failed to read byte");
  Char.code (Bytes.get buf 0)

(** Read multiple bytes from the I2C device
    @param fd File descriptor for the I2C device
    @param count Number of bytes to read
    @return List of byte values read
*)
let read_bytes fd count =
  let buf = Bytes.create count in
  let read_count = Unix.read fd buf 0 count in
  if read_count <> count then
    raise (I2C_Error (Printf.sprintf "Failed to read %d bytes (read %d)" count read_count));
  List.init count (fun i -> Char.code (Bytes.get buf i))

(** Write a byte to a register
    @param fd File descriptor for the I2C device
    @param reg Register address
    @param value Byte value to write
*)
let write_register fd reg value =
  write_bytes fd [reg; value]

(** Read a byte from a register
    @param fd File descriptor for the I2C device
    @param reg Register address
    @return Byte value read from register
*)
let read_register fd reg =
  write_byte fd reg;
  read_byte fd

(** Read multiple bytes from a register
    @param fd File descriptor for the I2C device
    @param reg Register address
    @param count Number of bytes to read
    @return List of byte values read
*)
let read_register_bytes fd reg count =
  write_byte fd reg;
  read_bytes fd count

(** Close the I2C device
    @param fd File descriptor for the I2C device
*)
let close_device fd =
  Unix.close fd
