open Delta_core
open Delta_sema
open Delta_codegen
open Delta_driver

let test_scope () =
  let pos = Location.{ line = 2; column = 3 } in
  let outer = Scope.declare Scope.empty ~pos "x" 1 in
  let inner = Scope.declare (Scope.enter_block outer) ~pos "x" 2 in
  assert (Scope.lookup outer "x" = Some 1);
  assert (Scope.lookup inner "x" = Some 2);
  match Scope.declare inner ~pos "x" 3 with
  | exception Diagnostic.Error (at, _) -> assert (Location.equal pos at)
  | _ -> failwith "duplicate declaration accepted"

let test_object_emission () =
  let generate context llmodule =
    let value = Llvm.const_int (Llvm.i32_type context) 42 in
    ignore (Llvm.define_global "answer" value llmodule)
  in
  let emit write =
    Linker.with_temp_file ".o" (fun path ->
        write path;
        assert ((Unix.stat path).st_size > 0);
        path)
  in
  match
    Target.with_compiled_module ~source:"test" ~emit_llvm:false
      ~verify_llvm:true ~generate emit
  with
  | Ok path -> assert (not (Sys.file_exists path))
  | Error (Target.Verification_failed msg | Target.Emission_failed msg) ->
      failwith msg

let () =
  test_scope ();
  test_object_emission ()
