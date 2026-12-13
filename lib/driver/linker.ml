open! Base

type error =
  | Spawn_failed of { program : string; reason : string }
  | Exited of { program : string; code : int }
  | Signaled of { program : string; signal : int }

let default_cc = if Sys.win32 then "gcc.exe" else "cc"

let absolute_path path =
  if Stdlib.Filename.is_relative path then
    Stdlib.Filename.concat (Stdlib.Sys.getcwd ()) path
  else path

let with_temp_file ?temp_dir suffix f =
  let path = Stdlib.Filename.temp_file ?temp_dir "deltac-" suffix in
  Exn.protect
    ~finally:(fun () ->
      if Stdlib.Sys.file_exists path then Stdlib.Sys.remove path)
    ~f:(fun () -> f path)

let stage_output ~output ~suffix f =
  let abs_output = absolute_path output in
  with_temp_file ~temp_dir:(Stdlib.Filename.dirname abs_output) suffix
    (fun staged ->
      let result = f staged in
      Stdlib.Sys.rename staged abs_output;
      result)

let rec waitpid_eintr pid =
  try snd (Unix.waitpid [] pid)
  with Unix.Unix_error (Unix.EINTR, _, _) -> waitpid_eintr pid

let link ~cc ~object_file ~output =
  let argv = [| cc; "-o"; output; object_file |] in
  match
    try
      Ok
        (waitpid_eintr
           (Unix.create_process cc argv Unix.stdin Unix.stdout Unix.stderr))
    with Unix.Unix_error (err, _, _) ->
      Error (Spawn_failed { program = cc; reason = Unix.error_message err })
  with
  | Error _ as err -> err
  | Ok (Unix.WEXITED 0) -> Ok ()
  | Ok (Unix.WEXITED code) -> Error (Exited { program = cc; code })
  | Ok (Unix.WSIGNALED signal | Unix.WSTOPPED signal) ->
      Error (Signaled { program = cc; signal })
