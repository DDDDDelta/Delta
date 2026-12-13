(** Source code positions using 1-based lines and 1-based Unicode scalar
    columns. *)

open! Base

type t = {
  line : int;  (** 1-based line number. *)
  column : int;  (** 1-based Unicode scalar value column on {!line}. *)
}

val dummy : t
(** Placeholder location [{ line = 0; column = 0 }] for synthetic nodes. *)

val of_lexing_pos : Stdlib.Lexing.position -> t
(** [of_lexing_pos p] converts a standard {!Stdlib.Lexing.position} into a {!t}.
    Relies on the lexer adjusting [pos_bol] for multibyte UTF-8 scalar values so
    that [pos_cnum - pos_bol + 1] equals the 1-based Unicode scalar column. *)

val equal : t -> t -> bool
val pp : Formatter.t -> t -> unit
val to_string : t -> string
