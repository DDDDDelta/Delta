open! Base
open Delta_core

(* Non-empty stack represented as (innermost_frame, enclosing_frames). *)
type 'a t = 'a Map.M(String).t * 'a Map.M(String).t list

let empty = (Map.empty (module String), [])
let enter_block (head, tail) = (Map.empty (module String), head :: tail)

let lookup (head, tail) name =
  match Map.find head name with
  | Some _ as found -> found
  | None -> List.find_map tail ~f:(fun frame -> Map.find frame name)

let declare (head, tail) ~pos name value =
  match Map.add head ~key:name ~data:value with
  | `Ok head -> (head, tail)
  | `Duplicate -> Diagnostic.error pos "duplicate declaration of '%s'" name
