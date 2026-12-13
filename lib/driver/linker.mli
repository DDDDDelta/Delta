(** External C linker invocation and atomic output-file staging. *)

open! Base

type error =
  | Spawn_failed of { program : string; reason : string }
  | Exited of { program : string; code : int }
  | Signaled of { program : string; signal : int }

val default_cc : string
(** Default C linker driver for the host platform (["gcc.exe"] on Windows,
    ["cc"] on Linux). *)

val with_temp_file : ?temp_dir:string -> string -> (string -> 'a) -> 'a
(** [with_temp_file ?temp_dir suffix f] allocates a temporary file with the
    given [suffix], passes its path to [f], and removes the file on exit if it
    still exists. *)

val stage_output : output:string -> suffix:string -> (string -> 'a) -> 'a
(** [stage_output ~output ~suffix f] runs [f staged_path] with a temporary file
    in [output]'s directory and atomically renames [staged_path] onto [output]
    only if [f] succeeds. Existing files at [output] are preserved on failure.
*)

val link :
  cc:string -> object_file:string -> output:string -> (unit, error) Result.t
(** [link ~cc ~object_file ~output] invokes [cc -o output object_file] and waits
    for termination, retrying on [EINTR]. *)
