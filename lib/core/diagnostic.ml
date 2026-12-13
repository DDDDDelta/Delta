open! Base

exception Error of Location.t * string

let error pos fmt =
  Stdlib.Format.kasprintf (fun message -> raise (Error (pos, message))) fmt

let format ~source (pos : Location.t) message =
  Printf.sprintf "%s:%d:%d: %s" source pos.line pos.column message
