open! Base

type t = { line : int; column : int }

let dummy = { line = 0; column = 0 }

let of_lexing_pos (p : Stdlib.Lexing.position) =
  { line = p.pos_lnum; column = p.pos_cnum - p.pos_bol + 1 }

let equal a b = a.line = b.line && a.column = b.column
let pp fmt { line; column } = Stdlib.Format.fprintf fmt "%d:%d" line column
let to_string pos = Stdlib.Format.asprintf "%a" pp pos
