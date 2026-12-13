(** Build-time discovery of LLVM 22 C compiler and linker flags.

    Uses [dune-configurator] to locate [llvm-config] (either from the
    [-llvm-config] option / [LLVM_CONFIG] environment variable or via [PATH]),
    verify that the installed LLVM major version is 22, and emit Dune S-exp flag
    files ([llvm_c_flags.sexp] and [llvm_link_flags.sexp]) consumed by
    [vendor/llvm]. *)

open! Base
module C = Configurator.V1

let required_major_prefix = "22."

let resolve_llvm_config c explicit =
  match explicit with
  | "" when Sys.win32 -> "llvm-config.exe"
  | "" -> (
      match C.which c "llvm-config-22" with
      | Some path -> path
      | None -> "llvm-config")
  | program -> program

let query c program args =
  C.Process.run_capture_exn c program args |> String.strip

let () =
  let llvm_config_opt = ref "" in
  let args =
    [
      ( "-llvm-config",
        Stdlib.Arg.Set_string llvm_config_opt,
        "PATH Path or command name for llvm-config (default: auto-detect)" );
    ]
  in
  C.main ~args ~name:"llvm_bindings" (fun c ->
      let program = resolve_llvm_config c !llvm_config_opt in
      let version = query c program [ "--version" ] in
      if not (String.is_prefix version ~prefix:required_major_prefix) then
        C.die "DeltaLang's OCaml bindings require LLVM 22, but %s returned %s"
          program version;
      let include_dir = query c program [ "--includedir" ] in
      let lib_dir = query c program [ "--libdir" ] in
      let libs =
        query c program [ "--link-shared"; "--libs" ]
        |> C.Flags.extract_blank_separated_words
      in
      C.Flags.write_sexp "llvm_c_flags.sexp" [ "-I"; include_dir ];
      C.Flags.write_sexp "llvm_link_flags.sexp" (("-L" ^ lib_dir) :: libs))
