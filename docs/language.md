# Functional Delta MVP — Language specification

**Design draft.** This specification defines the intended behavior of
single-file `.delta` programs. The [compiler and runtime design](compiler.md)
explains how to implement these rules. The examples are implementation targets.

Delta is a strict functional language with Hindley–Milner type inference,
immutable bindings, explicit mutable references and direct I/O. A program
starts at `main : () -> ()` after global initialization.

```delta
## Return the first element or stop the program.
firstOrFail : ['a] -> 'a
firstOrFail =
    | Nil => error "Expected a nonempty list"
    | Cons x _ => x

visits = ref 0

main : () -> ()
main () = {
    let names = ["Ada", "Grace"]
    visits~ = visits~ + 1
    println (firstOrFail names)
}
```

The proposed `println` primitive writes `Ada` followed by a newline. The
`error` branch never runs. Both branches type-check for any element type.

## Names and source text

- Identifiers are case-sensitive. Capitalization is a style convention.
  A type name and a value name can share a spelling, as in `ref`.
- `#` starts a line comment and `##` starts a documentation comment.
  `#* ... *#` comments can nest. Preserve line breaks inside comments when
  deciding whether two expressions belong to separate statements.
- A leading apostrophe marks a type variable such as `'a`. A closed character
  literal such as `'a'` denotes a `Char`. An unknown bare type name, such as
  `Innt`, is an error.
- Use ASCII for character and string literals in the MVP. `"abc"` expands to
  `['a', 'b', 'c']`. There is no `String` type or alias.

## Definitions and functions

A signature is optional and separate from its definition. Read free type
variables in a signature as universally quantified. The implementation must
work for every type promised by its signature.

```delta
identity : 'a -> 'a
identity x = x

compose : ('b -> 'c) -> ('a -> 'b) -> 'a -> 'c
compose f g x = f (g x)

add x y = x + y

example () = {
    let increment = add 1
    let double : Int -> Int
    let double n = n * 2
    compose double increment 4
}
```

- At file scope write `name = expr`. Inside a block use `let name = expr`.
  Top-level definitions must be unique. Local bindings may shadow earlier
  bindings. An ordinary initializer sees the previous binding of its name.
- `add x y = x + y` abbreviates `add = fn x y => x + y`, which abbreviates
  `add = fn x => fn y => x + y`. Functions are first-class and capture
  lexical bindings. Partial application produces a function.
- `f x y` groups as `(f x) y`. Evaluate `f` and `x`, apply them, then evaluate
  `y` and perform the second application. `a -> b -> c` groups to the right.
- `foo = 42` binds a value. `foo () = 42` defines a function called as `foo ()`.
  `()` is both the unit type and its sole value.
- Top-level functions support automatic self and mutual recursion. A local
  function can call itself and capture outer bindings. Local mutual recursion
  and polymorphic recursion are outside the MVP.
- Functions return the value of their body. There is no `return` keyword.

## Blocks and line breaks

A block sequences expressions and local bindings. Its final expression
supplies the result. A written trailing `;` inside the block discards that
result and yields `()`. A newline before `}` preserves the result.

```delta
square x = x * x;
double x = x + x

keep x = { let y = x + 1; y }    # Int
drop x = { let y = x + 1; y; }   # ()

keepAgain x = {
    let y = x + 1
    y
}
```

At file scope a written `;` only separates definitions. Both `square` and
`double` return `Int`. Multiple expressions in one function body require a
block, even on one line.

Use Scala 2-style newline inference. Indentation has no semantic effect.
A newline separates items when the preceding token can finish one, the
following token can begin another, and separators are enabled in that region.

- File scope and `{ ... }` enable separators. `( ... )` and `[ ... ]` suppress
  them. A nested block enables them again.
- Continue after incomplete syntax such as `=`, `=>` or a binary operator.
  A following `then`, `else` or branch `|` continues the current construct.
  A line starting with `|` after a complete expression attaches to that
  expression. Use an explicit separator to start a separate pattern lambda.
- An application split between complete operands needs grouping. Inside a
  block, `print x` and `print y` on separate lines are separate calls.
  Adding indentation alone cannot turn the second line into an argument.

```delta
result x y = (
    add
        x
        y
)
```

## Types and operations

| Form | Meaning |
| --- | --- |
| `Int` | Signed 64-bit integer, the only numeric type |
| `Char` | 8-bit character |
| `()` | Unit |
| `'a -> 'b` | Curried function |
| `ref 'a` or `'a~` | Mutable cell holding a value of type `'a` |
| `List 'a` or `['a]` | Immutable list |
| `[Char]` | Type of a string literal |

Literals have fixed types. No implicit conversions or operator overloading.
`+ - * / %` operate on `Int`. Unary minus also operates on `Int`.
`== != < <= > >=` compare two `Int` values and return `Bool`. This excludes
`true == false` and `'a' == 'b'`. Use pattern matching or explicit functions
for other types.

Integer addition, subtraction, negation and multiplication wrap modulo
2^64, interpreted as signed. Division truncates toward zero. A nonzero
remainder has the dividend's sign. Division and remainder by zero and
`INT64_MIN / -1` are runtime errors. Out-of-range integer literals are
compile-time errors. The signed minimum `-9223372036854775808` is valid.

`!` negates a `Bool`. `&&` and `||` short-circuit. Evaluate operands,
constructor arguments, list elements and record field initializers from
left to right. Evaluate only the selected arm of `if condition then a else b`.
The condition must be `Bool` and both arms must have the same type.

### Precedence

From tightest to loosest, use grouping, field access and postfix `~`,
application, prefix `-` and `!`, multiplicative operators, additive operators,
ordering comparisons, equality, `&&`, `||`, assignment, then postfix matching.
Application and ordinary arithmetic associate left. Comparisons do not
chain. Write `f (-1)` for a negative argument. `f x~` means `f (x~)`.

### References

`ref : 'a -> 'a~` allocates a fresh cell. Each postfix `~` adds one reference
layer in a type and removes one layer in an expression. Assigning through a
reference returns `()`. Rebinding an immutable variable with `=` is illegal.

```delta
swap : 'a~ -> 'a~ -> ()
swap x y = {
    let tmp = x~
    x~ = y~
    y~ = tmp
}

increment : Int~ -> ()
increment x = x~ = x~ + 1

exampleRef () = {
    let cell = ref 10
    let aliasCell = cell
    let nested = ref cell
    nested~~ = 42
    aliasCell~
}
```

The result is `42`. Both names point to the same inner cell.
Apply the **value restriction** to local and global bindings. In particular,
`ref []` must never be generalized to `forall 'a. ['a]~`. A single cell
cannot store integers through one use and be read as a list of booleans
through another.

## Data types and the prelude

The prelude supplies ordinary nominal algebraic data types. Type application
associates left. The first `|` in a constructor list is optional.

```delta
type Bool = true | false
type List 'a = Nil | Cons 'a (List 'a)
type Option 'a = None | Some 'a
type Result 'a 'e =
    | Ok 'a
    | Err 'e
```

`true` and `false` are constructors resolved by name, with no special lexical
status. `[1, 2]` expands to `Cons 1 (Cons 2 Nil)` and `[]` to `Nil`.
There is no `::` operator. List and boolean sugar always refers to the
registered prelude definitions.

Records are nominal and their fields are immutable. Fields may be separated
by commas or newlines. The compiler distinguishes records with identical
fields declared under different type names.

```delta
type Point = {
    x : Int
    y : Int
}

origin = Point { x = 0, y = 0 }

getX : Point -> Int
getX p = p.x
```

A field can hold a reference. Mutating its contents preserves the field's
identity. There are no mutable field declarations or record updates.

## Pattern matching

`expr | pattern => body` matches one evaluated value. Omitting the subject
constructs a one-argument pattern lambda. There is no `match` keyword.
Use parentheses around an inner match to delimit its branches.

```delta
absolute = | n if n < 0 => -n | n => n

unwrapOr fallback opt = opt
    | None => fallback
    | Some x => x

flatten opt = opt
    | Some inner => (inner | Some x => Some x | None => None)
    | None => None
```

- Try branches in source order. Support literals, variables, `_`, constructors
  and nested patterns. A visible constructor name denotes that constructor.
  Other bare names bind variables. Duplicate binders in one pattern are errors.
- Evaluate a guard only after its pattern matches, with the pattern bindings
  in scope. Guards must return `Bool`. On `false`, try the next branch without
  re-evaluating the subject. Execute only the selected body.
- Reject non-exhaustive matches. A guarded branch alone cannot establish
  coverage. Warn about unreachable branches. All bodies must agree in type.
- Patterns match one subject at a time. Multi-argument patterns and separate
  function-guard syntax are outside the MVP.

## Global initialization

All top-level names are visible throughout the file. Initialize eager values
in dependency order. A global initializer may use literals, other globals,
constructors, records, lists, `ref` allocation, arithmetic, conditionals,
matches, guards, blocks and function values.

Reject ordinary function applications, assignment and dereference anywhere
in the immediately evaluated initializer, including nested expressions,
guards and branch bodies. Check both arms even if one is statically dead.
Constructors and the built-in allocation form `ref x` are distinct from
ordinary calls. Stop this check at a function body, which runs only on
application. Reference allocation still obeys the value restriction.

```delta
c = a + b
a = 1
b = 2
chosen = Some c | Some x => x | None => 0
counter = ref chosen

readCounter () = counter~     # allowed inside a function
```

`c` is `3` regardless of declaration order. Reject an eager dependency cycle
such as `a = b + 1` and `b = a + 1` with a diagnostic showing `a → b → a`.
Calls from one function body to another do not form an initialization cycle.

## I/O and failure

The minimal proposed I/O surface uses `print : [Char] -> ()`,
`println : [Char] -> ()`, `putChar : Char -> ()` and `readLine : () -> [Char]`.
Convert other values explicitly, for example with `intToString : Int -> [Char]`.

### The error primitive

**`error : [Char] -> 'a`** accepts a message and never returns. It reports
the message and the source location of the call on standard error and
terminates with a nonzero exit status. There is no exception handler or
stack unwinding facility in Delta. No separate `Never` type is required.

```delta
divide : Int -> Int -> Result Int [Char]
divide x y = y
    | 0 => Err "Division by zero"
    | _ => Ok (x / y)

require : Result 'a [Char] -> 'a
require =
    | Ok x => x
    | Err message => error message
```

`Option` and `Result` let callers handle expected failures. Calling `require`
explicitly opts into termination on failure. A top-level initializer cannot
call `error`. A future proof language must exclude `error` from trusted proofs
and total computations.

## Scope and open questions

The MVP has one source file plus the prelude. Modules, arrays, tuples,
user-defined aliases and operators, pipelines, interfaces, effects in types,
dependent types and specialization are deferred. The proposed `[[...]]`
attribute syntax has no MVP proof or optimization semantics.

Open decisions include operator values such as `(+)`, partial application
of data constructors, record shorthand, patterns in local bindings, the
exact escape repertoire and the final prelude exports. This draft uses
`'a` for type variables and `['a]` for `List 'a`. These notations can be
finalized independently of the internal type representation.
