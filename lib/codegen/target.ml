open! Base
open Stdio

type error = Verification_failed of string | Emission_failed of string

let host_triple =
  if Sys.win32 then "x86_64-w64-windows-gnu" else "x86_64-unknown-linux-gnu"

let create_target_machine () =
  Llvm_all_backends.initialize ();
  let target = Llvm_target.Target.by_triple host_triple in
  let reloc_mode =
    if Sys.win32 then Llvm_target.RelocMode.Default
    else Llvm_target.RelocMode.PIC
  in
  Llvm_target.TargetMachine.create ~triple:host_triple ~cpu:"x86-64"
    ~level:Llvm_target.CodeGenOptLevel.None ~reloc_mode target

let with_module ~source machine f =
  let context = Llvm.create_context () in
  Exn.protect
    ~finally:(fun () -> Llvm.dispose_context context)
    ~f:(fun () ->
      let llmodule = Llvm.create_module context source in
      Exn.protect
        ~finally:(fun () -> Llvm.dispose_module llmodule)
        ~f:(fun () ->
          Llvm.set_target_triple host_triple llmodule;
          let layout = Llvm_target.TargetMachine.data_layout machine in
          Llvm.set_data_layout
            (Llvm_target.DataLayout.as_string layout)
            llmodule;
          f context llmodule))

let with_compiled_module ~source ~emit_llvm ~verify_llvm ~generate k =
  try
    let machine = create_target_machine () in
    with_module ~source machine (fun context llmodule ->
        generate context llmodule;
        if emit_llvm then (
          print_string (Llvm.string_of_llmodule llmodule);
          Out_channel.flush stdout);
        match
          if verify_llvm then Llvm_analysis.verify_module llmodule else None
        with
        | Some message -> Error (Verification_failed message)
        | None ->
            if verify_llvm then prerr_endline "Module verified successfully";
            let emit_object path =
              Llvm_target.TargetMachine.emit_to_file llmodule
                Llvm_target.CodeGenFileType.ObjectFile path machine
            in
            Ok (k emit_object))
  with Llvm_target.Error message -> Error (Emission_failed message)
