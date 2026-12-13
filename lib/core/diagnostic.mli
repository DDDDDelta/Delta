(** Compiler diagnostics for lexical, syntactic, and semantic errors. *)

open! Base

exception Error of Location.t * string
(** Raised when user source code violates lexical, syntactic, or semantic rules.
*)

val error : Location.t -> ('a, Formatter.t, unit, 'b) format4 -> 'a
(** [error pos fmt ...] formats a diagnostic message and raises
    [Error (pos, msg)]. *)

val format : source:string -> Location.t -> string -> string
(** [format ~source pos message] renders
    ["<source>:<line>:<column>: <message>"]. *)
