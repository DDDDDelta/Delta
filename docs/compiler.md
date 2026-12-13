# Functional Delta MVP — Compiler and runtime design

**Design draft.** The [language specification](language.md) defines the
observable behavior. The compiler uses OCaml, Dune, ocamllex, Menhir and
LLVM 22. The design adds a C++26 runtime for native `.delta` executables.

## Compile one file plus the prelude

Use small passes with explicit input and output invariants. Several passes
may share an IR. Preserve source ranges and binding identities through
lowering so diagnostics can refer back to user code.

| Stage | Result and invariant |
| --- | --- |
| Lex and resolve layout | Distinguish explicit `;` from inferred separators. Preserve positions across comments. |
| Parse | Surface AST retains list literals, patterns, guards, conditionals and local definitions. No type information is needed to parse sugar. |
| Collect and resolve | Give declarations stable IDs. Resolve names, constructor arities and prelude references before expanding sugar. |
| Check initializers | Reject forbidden operations and eager cycles. Produce a global initialization schedule. |
| Desugar | Core has unary functions, application, bindings, constructors, case analysis and primitive operations. |
| Infer and check | Infer HM types by dependency group, checking explicit signatures. Typed Core records types and instantiations. |
| Analyze and compile matches | Check coverage before lowering to tests, field reads and branches. Preserve guard order. |
| Normalize | Typed A-normal form (ANF) makes the evaluation order of intermediate computations explicit. |
| Convert closures | Represent escaping functions with code and captured environments. Lower direct self-tail calls to loops where applicable. |
| Select representations | Lower to a shared boxed calling convention. Insert primitive loads, allocations and stores. Erase type information once layout decisions are complete. |
| Emit and link | Generate LLVM IR, verify it, emit an object file, then link the C++ runtime and collector. |

This ordering describes dependencies. For example, the type checker needs
constructor signatures before typing patterns, and initializer validation
must distinguish constructor syntax from ordinary calls.

## Bootstrap and name resolution

1. Install primitive type constructors `Int`, `Char`, `Unit`, `ref` and the
   function arrow. Give `()`, postfix `~` and `->` their respective type forms.
2. Parse the prelude. Collect type declarations before resolving constructor
   fields, so recursive declarations such as `List` work.
3. Register and validate the identities of `Bool`, `true`, `false`, `List`,
   `Nil` and `Cons`. Check their arities and field types. The compiler can
   now give comparisons their `Bool` result and `error` its `[Char]` argument.
4. Check the prelude and extend the initial environment with its exports.
   `Option` and `Result` need no special code generation. Use the prelude's
   IDs when lowering sugar, regardless of local spelling.
5. Resolve the user's file against this environment. Collect all top-level
   names before checking their bodies. Keep type and value namespaces
   separate, allowing both the type `ref 'a` and the operation `ref x`.

The compiler may embed prelude source to avoid a path dependency. A public
language-item attribute mechanism is unnecessary for the first version.

Resolve a bare pattern name to a visible constructor or a fresh variable.
This treats `true` and `false` exactly like other nullary constructors. For
shadowing, resolve an ordinary local initializer in the old environment,
then extend it with a fresh symbol. Bind a recursive function's own name
before resolving its body. A closure keeps the original symbol even when
a later binding shadows its spelling.

## Two dependency graphs

| Graph | Edges | Cycles |
| --- | --- | --- |
| Type inference | Value references, including references inside functions | Infer mutually recursive functions together using strongly connected components. |
| Global initialization | References needed to construct a global value now | Reject cycles and report the chain of names and source positions. |

`even` and `odd` may call each other. Creating their closures does not call
either function. Conversely, `a = b` and `b = a` cannot initialize either
value. A topological sort of the second graph puts `a` and `b` before
`c = a + b` even if `c` appears first.

Walk immediate subexpressions, including guards and all branches. Reject
ordinary calls, assignment and dereference even inside a constructor.
Classify `ref x` as allocation by its resolved intrinsic ID. A nested call
such as `ref (readLine ())` still fails. A partially applied ordinary function
is also an application. Do not skip the value restriction for global cells.

For a function referring to a later global, capture a stable global slot
or generate a global lookup at invocation. Eagerly copying the current slot
contents into the closure would read a value before initialization.
Initialize every global once before invoking `main ()`. A source-order tie
breaker for independent initializers is a proposed way to make diagnostics
deterministic.

## Types and checking

The following OCaml sketch shows the entire monotype representation.
`Forall` belongs to a type scheme, outside the monotype grammar.

```ocaml
type ty =
  | TVar of int
  | TCon of Type_id.t * ty list

type scheme = Forall of int list * ty
```

| Surface type | Internal representation, using symbolic IDs |
| --- | --- |
| `Int` | `TCon (int_id, [])` |
| `Char` | `TCon (char_id, [])` |
| `()` | `TCon (unit_id, [])` |
| `Bool` | `TCon (bool_id, [])` |
| `[Char]` | `TCon (list_id, [TCon (char_id, [])])` |
| `'a~` | `TCon (ref_id, [TVar 0])` |
| `'a -> 'a` | `TCon (arrow_id, [TVar 0; TVar 0])` |

- Validate constructor arity. Unify equal constructor IDs componentwise.
  Bind a type variable only after the occurs check rules out an infinite
  type. Instantiate quantified variables freshly at each use.
- Infer recursive groups using monomorphic placeholders. Generalize eligible
  variables only after checking the whole group. Check signature generality,
  so `bad : 'a -> 'a` with `bad x = 1` fails.
- Apply the value restriction to prevent a shared cell from receiving
  several incompatible types. Under a conservative restriction, use
  `reverse xs = foldl (fn acc x => Cons x acc) [] xs` to keep a function
  polymorphic. A partial application alone need not generalize.
- `error` has scheme `forall 'a. [Char] -> 'a`. Instantiating the result
  lets it inhabit a branch of any expected type. Its non-returning behavior
  is essential. No coercions, operator dictionaries or bottom type are needed.

## Core and ANF

**Typed Core** records the type of each simplified expression. **ANF**
restricts the shape of computations. An expression can have both properties.
For instance, with `next : () -> Int`, the source expression
`next () - next ()` has the following representations in IR pseudocode.

```text
Typed Core
  sub_int (apply next ()) (apply next ()) : Int

Typed ANF
  let left  : Int = apply next ()
  let right : Int = apply next ()
  let diff  : Int = sub_int left right
  diff
```

If `next` returns successive numbers starting at ten, the result is `-1`.
Reversing these calls would produce `1`. Preserve left-to-right order even
for curried applications. `f (g x) (h y)` first evaluates `g x`, applies `f`
to that result, then evaluates `h y` and performs the final application.

Normalize branches separately. The right operand of `&&` or `||` must
stay inside its selected branch. For example, `p () && q ()` lowers to

```text
let t = apply p ()
case t of
    true  -> apply q ()
    false -> false
```

`if`, `!` and `||` can likewise lower to boolean cases. A pattern lambda
introduces a fresh parameter and a case on it. For a guarded pattern,
failure resumes at the next candidate branch with the original subject.
Never evaluate the subject twice or hoist a guard before its pattern test.

## Runtime and code generation

Use a **fully boxed** representation with a single pointer-sized `Value`
at generic call boundaries. All callers share one compiled `identity`.
The MVP has no monomorphization, specialization attributes or
automatic specialization.

| Value | Planned storage |
| --- | --- |
| `Int` | Box holding a full signed 64-bit payload |
| `Char` | 8-bit payload, shareable through 256 static objects |
| Unit and nullary constructors | Shared static objects |
| Lists, other ADTs and records | Tagged blocks with boxed fields |
| `ref` | A mutable cell containing a `Value` |
| Function | Code pointer plus a captured environment |

Unbox operands for primitive arithmetic and box the result. Avoid LLVM
signed-overflow assumptions for wrapping arithmetic. Check exceptional
division cases before emitting operations with undefined or poison results.

The OCaml compiler generates object code. The target program uses a C++26
runtime with a C ABI and Boehm GC. Link with a C++-capable driver or explicitly
supply the C++ runtime libraries. Initialize the collector before allocating
Delta objects. Keep live heap references visible to the collector. Avoid
depending on deterministic C++ destructors for collected storage.

### Non-returning failure

The runtime reports the ASCII message and source location to standard
error, then exits with a nonzero status. An example ABI passes the boxed
character list, a source filename and one-based line and column numbers.

```llvm
declare void @delta_error(ptr, ptr, i32, i32) noreturn

define ptr @fail_example(ptr %message, ptr %file) {
entry:
  call void @delta_error(ptr %message, ptr %file, i32 12, i32 9)
  unreachable
}
```

The C++ entry point can use `extern "C" [[noreturn]] void`. No dummy
`Value` flows out of the error path and it contributes no incoming edge to
a merge block. If `error` is passed as a function value, its wrapper must
respect the closure calling convention and retain call-site information.

## Acceptance checks for the future compiler

These cases define expected behavior for the new compiler. They have not
yet been run.

Both of these functions must return without calling `error`.

```delta
testAnd () = false && error "unreachable"
testOr () = true || error "unreachable"
```

| Case | Expected behavior |
| --- | --- |
| `{ 1; 2 }` versus `{ 1; 2; }` | Returns `2` versus `()` |
| `f x = x;` followed by another definition | No discarded function result or joined declarations |
| `testAnd ()` and `testOr ()` | Return `false` and `true` respectively |
| `if true then 7 else error "unused"` inside a function | Type `Int`, result `7` |
| `error "bad input"` on an executed path | Nonzero exit, message and location on stderr |
| `'a` in a signature and `'a'` in a body | Type variable and character token respectively |
| `"abc"` and `['a', 'b', 'c']` | Same list structure and type |
| `true == false` | Reject because equality takes two integers |
| A closure captures `x` before a later `let x` | Closure sees the earlier binding |
| One `ref []` used for both integers and booleans | Reject incompatible element types |
| Global `c = a + b` written before `a` and `b` | Initialize both dependencies before `c` |
| Eager `a → b → a` versus recursive functions | Report the eager cycle and accept function recursion |
| A guard alone covers the last constructor | Report a non-exhaustive match |
| A long directly tail-recursive list traversal | Bounded call-stack use |
