# δ Delta

Delta is an experimental, strictly evaluated functional language with
Hindley–Milner type inference, pattern matching and explicit mutable references.

## MVP design

- [Language specification](docs/language.md) covers the syntax, type rules and behavior of `.delta` programs.
- [Compiler and runtime design](docs/compiler.md) covers the OCaml compiler passes, LLVM backend, C++26 runtime and acceptance tests.

```delta
firstOrFail : ['a] -> 'a
firstOrFail =
    | Nil => error "Expected a nonempty list"
    | Cons x _ => x

main () = println (firstOrFail ["Hello, Delta!"])
```

## Building and testing the compiler infrastructure

The example above shows the planned language. The `.delta` frontend is
pending, so `deltac` currently provides help and version information only.
The tests exercise lexical scopes and diagnostics, then generate LLVM IR
directly to check verification, object emission and temporary file cleanup.

### Get the source

Clone Delta with its pinned [LLVM OCaml bindings](https://github.com/DDDDDelta/llvm-ocaml-bindings).

```sh
git clone --recurse-submodules https://github.com/DDDDDelta/Delta.git
cd Delta
```

For an existing checkout, run `git submodule update --init --recursive`
after pulling changes to the submodule revision.

### Prerequisites

* **OCaml 4.14 or later**, with [opam](https://opam.ocaml.org/doc/Install.html) and Dune 3.14+
* **LLVM 22** with development headers and a shared library, plus a C toolchain
* **x86-64 Windows or Linux**

### Build and run on Windows

Install native opam and set up an OCaml switch using the [OCaml on Windows guide](https://ocaml.org/docs/ocaml-on-windows). Install GCC and LLVM in the MSYS2 environment used by the switch. For **UCRT64**, run:

```bash
pacman -S --needed mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-llvm
```

Check that `llvm-config --version` reports LLVM 22. The build script in
`vendor/llvm/config/discover.ml` uses this installation to build the bindings.
Set `LLVM_CONFIG` to select a specific `llvm-config` executable.

From the project directory in PowerShell, use `opam exec` to run Dune in the switch environment:

```powershell
opam install . --deps-only
opam exec -- dune build
opam exec -- dune runtest
opam exec -- dune build @fmt
opam exec -- dune exec deltac -- --help
```

Keep the MSYS2 environment's `bin` directory on `PATH` so the build can find GCC and the tests can load the LLVM DLL.

### Build and run on Linux

Use an OCaml switch with `llvm-config-22` (or `llvm-config` from LLVM 22) and `cc` on `PATH`. On Debian-based systems, `llvm-22-dev` supplies the LLVM headers and libraries.

```bash
opam install . --deps-only
dune build
dune runtest
dune build @fmt
dune exec deltac -- --help
```

For a WSL checkout on a Windows drive, set `DUNE_BUILD_DIR` to a directory on the Linux filesystem before building.

## License

This project is licensed under

* **📜 GNU General Public License, Version 3**

You are free to use, modify, and share the code, so long as you keep it open-source under the same license and provide the source.
The software comes without warranty.
