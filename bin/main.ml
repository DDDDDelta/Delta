open Cmdliner

let version =
  match Build_info.V1.version () with
  | Some v -> Build_info.V1.Version.to_string v
  | None -> "0.1.0"

let () =
  let doc = "Delta compiler (source compilation is not yet available)" in
  let banner = "deltac " ^ version in
  let info = Cmd.info "deltac" ~version:banner ~doc in
  let show_version = Arg.(value & flag & info [ "V" ] ~doc:"Show version.") in
  let show_help = Arg.(value & flag & info [ "h" ] ~doc:"Show help.") in
  let run help version =
    if help || not version then `Help (`Plain, None)
    else `Ok (print_endline banner)
  in
  exit (Cmd.eval (Cmd.v info Term.(ret (const run $ show_help $ show_version))))
