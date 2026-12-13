(** Persistent lexical scope stack backed by {!Base.Map}.

    Each nested block pushes a fresh immutable frame onto the stack. Lookups
    search from the innermost frame outward (enabling shadowing), while
    declarations reject duplicates within the innermost frame only. *)

open! Base
open Delta_core

type 'a t

val empty : 'a t
(** A scope containing a single empty top-level frame. *)

val enter_block : 'a t -> 'a t
(** Push a new empty lexical frame on top of the current scope. *)

val lookup : 'a t -> string -> 'a option
(** [lookup scope name] returns the innermost binding for [name], if any. *)

val declare : 'a t -> pos:Location.t -> string -> 'a -> 'a t
(** [declare scope ~pos name value] binds [name] to [value] in the innermost
    frame.
    @raise Delta_core.Diagnostic.Error
      if [name] is already declared in the innermost frame. *)
