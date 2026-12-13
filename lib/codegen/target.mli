(** LLVM target configuration, module lifecycle, IR verification, and object
    code emission. *)

open! Base

type error = Verification_failed of string | Emission_failed of string

val host_triple : string
(** LLVM target triple for the current host platform (["x86_64-w64-windows-gnu"]
    on Windows, ["x86_64-unknown-linux-gnu"] on Linux). *)

val with_compiled_module :
  source:string ->
  emit_llvm:bool ->
  verify_llvm:bool ->
  generate:(Llvm.llcontext -> Llvm.llmodule -> unit) ->
  ((string -> unit) -> 'a) ->
  ('a, error) Result.t
(** [generate context llmodule] populates a module configured for {!host_triple}.
    After optional IR printing and verification, [k emit_object] can write a
    relocatable object with [emit_object path]. The context, module and emitter
    are valid only within this call. *)
