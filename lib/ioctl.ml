(** Shared ioctl interface using ctypes *)

open Ctypes
open Foreign
open Unsigned

(** ioctl system call *)
let ioctl_int = foreign "ioctl" (int @-> ulong @-> ptr void @-> returning int)

(** Get errno location *)
let errno_location = foreign "__errno_location" (void @-> returning (ptr int))

(** Get current errno value
    @return Current errno value
*)
let get_errno () =
  let errno_ptr = errno_location () in
  !@errno_ptr

(** Helper to call ioctl with a pointer to data - accepts int32 for 32-bit compatibility
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @param data_ptr Pointer to data for the ioctl call
*)
let ioctl fd (request : int32) data_ptr =
  let result = ioctl_int fd (ULong.of_int64 (Int64.of_int32 request)) data_ptr in
  if result < 0 then
    let errno_val = get_errno () in
    failwith (Printf.sprintf "ioctl failed with code %d (errno %d: %s)"
              result errno_val (Unix.error_message (Unix.EINVAL)))

(** Helper to call ioctl with a uint8 value
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @param value 8-bit value to send
*)
let ioctl_uint8 fd (request : int32) value =
  let data = allocate uint8_t (UInt8.of_int value) in
  ioctl fd request (to_voidp data)

(** Helper to call ioctl with a uint32 value
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @param value 32-bit value to send
*)
let ioctl_uint32 fd (request : int32) value =
  let data = allocate uint32_t (UInt32.of_int32 value) in
  ioctl fd request (to_voidp data)

(** Helper to call ioctl and read back a uint8 value
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @return 8-bit value returned by ioctl
*)
let ioctl_read_uint8 fd (request : int32) =
  let data = allocate uint8_t (UInt8.of_int 0) in
  ioctl fd request (to_voidp data);
  UInt8.to_int !@data

(** Helper to call ioctl and read back a uint32 value
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @return 32-bit value returned by ioctl
*)
let ioctl_read_uint32 fd (request : int32) =
  let data = allocate uint32_t (UInt32.of_int32 0l) in
  ioctl fd request (to_voidp data);
  UInt32.to_int32 !@data

(** Helper to call ioctl with a direct value (not a pointer) - for ioctls like I2C_SLAVE
    @param fd File descriptor (as int)
    @param request ioctl request code (int32)
    @param value Integer value to pass directly (not as pointer)
*)
let ioctl_value fd (request : int32) value =
  let value_as_ptr = ptr_of_raw_address (Nativeint.of_int value) in
  let result = ioctl_int fd (ULong.of_int64 (Int64.of_int32 request)) (to_voidp value_as_ptr) in
  if result < 0 then
    let errno_val = get_errno () in
    failwith (Printf.sprintf "ioctl failed with code %d (errno %d: %s)"
              result errno_val (Unix.error_message (Unix.EINVAL)))

(** Convert Unix.file_descr to int for ioctl
    @param fd Unix file descriptor
    @return Integer file descriptor
*)
let fd_to_int (fd : Unix.file_descr) : int =
  Obj.magic fd
