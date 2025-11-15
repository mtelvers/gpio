(** SPI interface for Raspberry Pi using ctypes *)

type device = {
  fd: Unix.file_descr;
  device_path: string;
}

exception SPI_Error of string

(* SPI ioctl request codes - int32 for consistency *)
let spi_ioc_magic = 0x6B (* 'k' *)
let spi_ioc_wr_mode        = 0x40016B01l
let spi_ioc_wr_bits_per_word = 0x40016B03l
let spi_ioc_wr_max_speed_hz  = 0x40046B04l

(* SPI Mode 0: CPOL=0, CPHA=0 (clock idle low, sample on leading edge) *)
let spi_mode_0 = 0

(** Configure SPI parameters using ioctl
    @param fd File descriptor for the SPI device
    @param mode SPI mode (0-3)
    @param bits_per_word Bits per word (typically 8)
    @param speed_hz SPI clock speed in Hz
*)
let configure_spi fd mode bits_per_word speed_hz =
  try
    let fd_int = Ioctl.fd_to_int fd in
    Ioctl.ioctl_uint8 fd_int spi_ioc_wr_mode mode;
    Ioctl.ioctl_uint8 fd_int spi_ioc_wr_bits_per_word bits_per_word;
    Ioctl.ioctl_uint32 fd_int spi_ioc_wr_max_speed_hz (Int32.of_int speed_hz)
  with
  | Failure msg ->
      raise (SPI_Error (Printf.sprintf "Failed to configure SPI: %s" msg))

(** Open an SPI device with proper configuration
    @param mode SPI mode (default: spi_mode_0)
    @param bits_per_word Bits per word (default: 8)
    @param speed_hz SPI clock speed in Hz (default: 1000000)
    @param device_path Path to SPI device (e.g., "/dev/spidev0.0")
    @return Device handle
*)
let open_device ?(mode=spi_mode_0) ?(bits_per_word=8) ?(speed_hz=1000000) device_path =
  try
    let fd = Unix.openfile device_path [Unix.O_RDWR] 0o666 in
    (* Configure SPI parameters *)
    configure_spi fd mode bits_per_word speed_hz;
    { fd; device_path }
  with
  | Unix.Unix_error (err, _, _) ->
      raise (SPI_Error (Printf.sprintf "Failed to open %s: %s"
                        device_path (Unix.error_message err)))
  | Failure msg ->
      raise (SPI_Error (Printf.sprintf "Failed to configure SPI: %s" msg))

(** Close the SPI device
    @param dev Device handle
*)
let close_device dev =
  try
    Unix.close dev.fd
  with
  | Unix.Unix_error (err, _, _) ->
      raise (SPI_Error (Printf.sprintf "Failed to close %s: %s"
                        dev.device_path (Unix.error_message err)))

(** Write bytes to the SPI device
    @param dev Device handle
    @param bytes Bytes to write
*)
let write dev bytes =
  try
    let len = Bytes.length bytes in
    let written = Unix.write dev.fd bytes 0 len in
    if written <> len then
      raise (SPI_Error (Printf.sprintf "Incomplete write: %d/%d bytes" written len))
  with
  | Unix.Unix_error (err, _, _) ->
      raise (SPI_Error (Printf.sprintf "Failed to write to %s: %s"
                        dev.device_path (Unix.error_message err)))

(** Write a list of bytes to the SPI device
    @param dev Device handle
    @param byte_list List of byte values to write
*)
let write_bytes dev byte_list =
  let bytes = Bytes.create (List.length byte_list) in
  List.iteri (fun i b -> Bytes.set bytes i (Char.chr b)) byte_list;
  write dev bytes
