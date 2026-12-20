# pasc and pascdb: design and internals

This is a map of the source for whoever has to change pasc or pascdb: what
each file holds, how a program travels from source text to a running VM,
who calls whom, why things are written the way they are, and how to test
and release a change. Read sections 1 to 3 first; the rest can be read in
any order, as a reference.

The user's view (options, messages, the pascdb page) is in the
[user guide](userguide.md). In the PDF, the names of files, functions,
classes and globals are links to the source, as acme addresses relative to
the PDF (B3 on them in apdf opens it there).

## 1. What the programs are

**pasc** runs programs written in the restricted Free Pascal dialect of
the course. It is a pure Python 3 program (3.7 or later, no dependencies).
It compiles the source into an in-memory bytecode, reporting errors as
`file:line:col: error: message`, and then runs the bytecode on a virtual
machine. The goal is that a course program behaves exactly as when built
with fpc 3.2.2 for a 64-bit target with

    {$mode objfpc}{$H-}{$R+}{$T+}{$Q+}{$V+}{$D+}{$X-}

including output formatting, run-time error numbers and exit statuses,
plus a set of teaching aids that fpc lacks (random uninitialised memory,
leak reports, `stack()`, style warnings, indentation errors, ...).

**pascdb** is a stepper that runs on top of pasc. It compiles the program
with pasc's compiler (adding `LINE` instructions), runs it on pasc's VM in
a background thread, and shows it in a browser page served by a small
local HTTP server: the source with the current statement, the data as
boxes and arrows, the stack, the raw memory, the registers and bytecode,
and the input files.

Two rules shaped everything:

1. **Only what the course uses.** pasc implements the features that the
   course programs (`../src/*.p`, next to the checkout) use, and rejects
   the rest with a compile error, even if fpc would accept it. Sets,
   dynamic arrays, nested routines, `exit`, `break`, `inc`, `with`, `const`
   parameters and units other than `math` are rejected on purpose. Before
   adding a feature, check that the course needs it.
2. **fpc is the oracle.** Whenever pasc and fpc could differ, fpc is right
   unless the difference is a deliberate teaching aid or one of the known
   differences in section 13. The test suites compare pasc against fpc's
   recorded results.

## 2. Layout of the repository

pasc never imports pascdb. pascdb imports `pasclib/` and adds only
`pascdblib/`. The source files use tabs for indentation, and so does every
example and test program.

### 2.1 The command lines

| File | What is in it |
|---|---|
| `pasc.py` | command line of pasc: `main`, `compile_file` (read, parse, compile, print the errors or warnings), `usage` |
| `pascdb.py` | command line of pascdb: `main` compiles with `debug=True` and calls the server |
| `pasc`, `pascdb`, `pasc.bat`, `pascdb.bat` | launchers to run from a checkout |

### 2.2 pasclib: lexer, parser, compiler and VM

| File | What is in it |
|---|---|
| `pasclib/__init__.py` | `VERSION`, the one place the version is set |
| `pasclib/lexer.py` | source text to tokens: `tokenize`, `Token`, `KEYWORDS`, `SYMBOLS` |
| `pasclib/parser.py` | tokens to syntax tree: `parse`, `Parser` (recursive descent) |
| `pasclib/ast.py` | the syntax tree: `Node`, and the node classes made with `node` |
| `pasclib/types.py` | Pascal types, sizes, compatibility: `Type` and its subclasses, `same_type`, and the predefined types (`INTEGER`, `INT64`, `CHAR`, `BOOLEAN`, `REAL`, `SINGLE`, `STRING`, `TEXT`, `NIL`) |
| `pasclib/compiler.py` | type checker and bytecode generator: `compile_program`, `Compiler`, `Sym`, `Ex`, `Routine` |
| `pasclib/code.py` | the bytecode: `OPS`, `Program` (with its disassembler), `RoutineInfo` |
| `pasclib/vm.py` | the virtual machine and the run-time library: `VM`, `MT19937` (fpc's random numbers), [`vm.run()`][vm.run] |
| `pasclib/textio.py` | Pascal text files with FPC's reading rules: `TextFile`, `std_files` |
| `pasclib/fmt.py` | FPC's formatting of reals and its conversions: `real_to_str`, `val_int`, `val_real`, `val_enum`, `fpc_round`, `intpower`, `power`, `arctan`, `to_single` |
| `pasclib/errors.py` | `CompileError`, `RunError`, `Halt`, and FPC's error names `RTE_NAMES` and `EXCEPTIONS` |
| `pasclib/debug.py` | what `stack()` prints (`dump_stack`, `Formatter`, `Pretty`) and the `leak_report` |
| `pasclib/indent.py` | indentation errors and the tabs warning: `check_indentation`, `Indent` |
| `pasclib/lint.py` | style warnings: `lint_program`, and the checks that may be errors, `structure_findings` and `anonymous_types` |
| `pasclib/limits.py` | `LIMITS`, the table of limits and switches of the style checks |
| `pasclib/userlimits.py` | `apply`: the user's overrides of the limits, from `~/.pasclimits` |

### 2.3 pascdblib: the stepper

| File | What is in it |
|---|---|
| `pascdblib/server.py` | pascdb's HTTP server and the session driving the VM: `serve`, `make_handler`, `Session`, `Sink` |
| `pascdblib/snapshot.py` | JSON description of a stopped VM: `snapshot`, `final_snapshot`, `Describer` |
| `pascdblib/ui.html` | the whole pascdb page (HTML, CSS and JavaScript) |

### 2.4 Everything else

| Path | What it is |
|---|---|
| `tests/` | test suites: `tests/run_tests.py`, `tests/difftest.py`, `tests/lint_test.py`, `tests/features_test.py`; `tests/gen_expected.py` records fpc's results and `tests/cases.py` finds the course programs and their input (section 15) |
| `tests/expected/`, `tests/extra/`, `tests/lint/`, `tests/features/` | fpc's results for the course programs; edge cases and fpc's results for them; programs with the warnings they must give; programs for the teaching features |
| `packaging/` | installers: `packaging/windows/pasc.iss`, `packaging/macos/build-pkg.sh`, `packaging/linux/install.sh`; `packaging/install-local.sh` for this user's machine; `packaging/docs/build-pdf.py` for the student's guide; `packaging/smoke.p` and `packaging/smoke_pascdb.py`, quick checks of a build |
| `.github/workflows/release.yml` | CI: tests, installers, GitHub release (section 16) |
| `docs/` | this document and the user guide (`docs/design.md`, `docs/userguide.md` and their PDFs), `docs/build.sh` to make the PDFs, `docs/shots.py` to take the screenshots in `docs/img/` of the programs in `docs/examples/` |
| `bin/` | `bin/md2pdf`, a copy of the script that makes PDFs from Markdown, described in `bin/README.md` |
| `branding/` | the logo and the GitHub preview, described in `branding/README.md` |
| `README.md`, `INSTALAR.md`, `RELNOTES` | overview; installation guide for students (Spanish); a note for each change |

## 3. The pipeline and who calls whom

```
prog.p --lexer--> tokens --parser--> AST --indent--> (indentation errors)
                                      |
                                      +--compiler--> code.Program --vm--> run
                                      |       (type check, bytecode, warnings)
                                      +--lint (unless -w)-----> style warnings
```

* `main` in `pasc.py` reads the options and calls `compile_file`, which
  reads the file as Latin-1 (so every byte is a char, as in fpc), calls
  `parse` (`pasclib/parser.py`) and `compile_program`
  (`pasclib/compiler.py`), and prints the warnings.
* With `-S`, `main` in `pasc.py` prints `Program.disassemble`; with `-c` it
  stops there; else its exit status is that of [`vm.run()`][vm.run].
* `parse` (`pasclib/parser.py`) makes a `Parser`, which calls `tokenize`
  (`pasclib/lexer.py`), and returns `Parser.parse_program`'s tree with the
  tokens and the source kept in it (`tree.tokens`, `tree.source`).
* `compile_program` (`pasclib/compiler.py`) calls `check_indentation`
  (`pasclib/indent.py`), `Compiler.program`, then `structure_findings` and
  `anonymous_types` and, unless `-w`, `lint_program` (`pasclib/lint.py`). It
  returns a `code.Program`, with its `warnings` sorted by position when
  there are style warnings.
* `Compiler.program` calls `Compiler.declarations` (and it,
  `Compiler.routine` for each routine), `Compiler.stmt` for the main body,
  and `Compiler.assemble`. Statements call `Compiler.expr` for their
  expressions.
* [`vm.run()`][vm.run] makes a `vm.VM` and calls
  `VM.run`, which runs `VM.loop`. The loop calls
  `VM.slow` for the less frequent instructions, and it `VM.fn` (math),
  `VM.wr` and `VM.rd` (files) and `VM.sys` (the rest of the library).
* `VM.rd`, `VM.wr` and `VM.sys` use `TextFile` (`pasclib/textio.py`) and the
  conversions of `pasclib/fmt.py`; `VM.slow` calls `dump_stack` and `VM.run`
  `leak_report` (`pasclib/debug.py`).
* `main` in `pascdb.py` calls `parse` (`pasclib/parser.py`),
  `compile_program` (`pasclib/compiler.py`) and `serve`
  (`pascdblib/server.py`).
* `serve` (`pascdblib/server.py`) makes a `Session`, whose thread runs
  `VM.run`; the VM calls back `Session.hook` and `Session.ihook`. The page
  asks for `Session.state`, which calls `snapshot`
  (`pascdblib/snapshot.py`).

The options reach the compiler as arguments of `compile_program()`: `lint`
(off with `-w`), `debug` (pascdb), `early_globals` (`-g`), `enforce` (off
with `-L`) and `relaxed` (`-R`: the course's own rules, such as indentation,
limits, globals last and no I/O in functions, are only warnings; it implies
the other two). Those of the VM are arguments of
[`vm.run()`][vm.run]: the stack size (`--stack`),
`randomize` (off with `-z`), `seed` (`--seed`) and `datafile` (`--datos`:
the name every file the program assigns gets, for grading).

Every compile error is an `errors.CompileError` (file, line, column, message)
raised at the first problem: there is no error recovery, as in fpc's usual
behaviour for these programs. The messages use fpc's wording where fpc has
an equivalent message (the tests check the line of the first error against
fpc's).

## 4. Lexer

`tokenize` (`pasclib/lexer.py`) returns a list of `Token`s, each with its
`kind`, `value`, `text`, `line` and `col`. Kinds are `id`, `kw`, `int`,
`real`, `str`, `sym` and `eof`.

* Identifiers and keywords are case-insensitive: `value` is the lowercase
  key used for lookups and `text` is the spelling, kept for messages and
  for the naming-style checks.
* `KEYWORDS` is the set of words reserved in objfpc mode, so a program
  cannot use, for example, `object` or `class` as a name, as in fpc.
* `Token.desc` is how fpc names a token in its "expected but found" errors.
* Comments are `{ }` (nesting), `(* *)` and `//`. Directives `{$...}` are
  skipped: pasc always uses the semantics of the `{$mode objfpc}...` line.
* Strings are `'...'` with `''` for a quote and `#65` / `#$41` char codes
  glued to them; their value is `bytes`.
* Columns count characters, with a tab counting as one; the indentation
  checker converts to visual columns itself (tabs every 8).

## 5. Parser and syntax tree

`Parser` (`pasclib/parser.py`) is a plain recursive-descent parser over the
token list, with the helpers `Parser.next`, `Parser.peek`,
`Parser.expect_kw`, `Parser.expect_sym` and `Parser.expect_id`. There is one
method per construct:

* declarations (`pasclib/parser.py`): `parse_program`, `parse_decls`, `parse_consts`,
  `parse_types`, `parse_vars`, `parse_routine`, `parse_param_type`,
  `parse_type`, and `parse_init` for typed constant initialisers;
* statements (`pasclib/parser.py`): `parse_compound`, `parse_stmt_list`, `parse_stmt`,
  `parse_stmt1`, `parse_case`, `parse_branch`;
* expressions (`pasclib/parser.py`): `parse_expr`, `parse_simple`, `parse_term`,
  `parse_power`, `parse_factor`, `parse_designator`, and `parse_postfix` for
  `a[i]`, `r.f`, `p^` and calls.

Nodes are classes made by `ast.node`, a name and its fields. Every node has
`line` and `col` (its start). Names are pairs `(key, text)` or `Name`
nodes. Some nodes record more: `endline` on compound statements, `endpos`
on the program, and `tok0` and `tok1`, the range of tokens of a statement,
used by the indentation checker, the linter and pascdb. The node list in
`pasclib/ast.py` is short and readable: it is the best summary of the
language pasc accepts.

A `case` branch may hold several statements without `begin`/`end`
(`Parser.parse_branch`): they end at `end`, `else`, `otherwise` or the start
of the next label list, which `Parser.branch_ends` recognises by scanning
constants, ranges and commas up to a `:` (there are no goto labels, so no
statement looks like that). They are kept as an `ast.Compound` with
`bare = True`, which the indentation checker checks as a list under the
label.

Things the parser rejects directly (because they are outside the subset)
produce errors there: nested routines, open array and `const` parameters,
procedure directives, variant records, dynamic arrays, sets, and
unsupported statements (`with`, `goto`, ...). Things that need types or the
symbol table (such as an `exit` that is really a call) are left to the
compiler.

## 6. Types

Types (`pasclib/types.py`) are objects, compared by identity except where
`same_type` says otherwise.

| Class | Pascal types | Size | Notes |
|---|---|---|---|
| `types.OrdType` | integer, int64, char, boolean, enumerations, subranges | 1, 2, 4 or 8 | `kind` is int/char/bool/enum; `lo`, `hi`; `base` is the host type of a subrange; `OrdType.root` decides assignment compatibility, `OrdType.contains` whether a range check is needed |
| `types.RealType` | real (double) | 8 | `types.SINGLE` is the type of real constants exact in single precision, as in fpc, and of their operations; no variable has it |
| `types.StringType` | string, string[n] | n+1 | shortstring: length byte then chars |
| `types.ArrayType` | arrays | count * elem | `index` is a `types.OrdType`; `lo`, `hi`, `count`; `ArrayType.is_chararray` |
| `types.RecordType` | records | sum of fields | `fields`: key -> (offset, type, spelling), in order; no padding (FPC packs these records the same way for the course's types) |
| `types.PointerType` | `^T` | 8 | `target` may be resolved later (forward pointer types) |
| `types.NilType` | the type of `nil` | 8 | |
| `types.FileType` | text | 8 | holds a VM file handle (an index in `vm.files`) |

Sizes follow FPC on 64-bit targets: `integer` is 32 bits (objfpc mode),
a subrange takes the smallest of 1/2/4/8 bytes that holds it, enumerations
take 4 bytes, pointers 8. Getting the sizes right matters: they show in
pascdb's memory view and in range checks on stores.

The attribute `mk` of a scalar type is the letter of Python's `struct`
module used to load and store it: `b B h H i I q Q` (8 to 64 bits,
signed/unsigned) and `d` for a double.

## 7. The compiler

`Compiler` (`pasclib/compiler.py`) is a single class that checks types and
emits code in one walk over the tree. It is the largest module (about 2000
lines) and the one most changes touch.

### 7.1 Main data structures

* **`compiler.Sym`**: a symbol table entry. `kind` is `const`, `var`, `type`,
  `routine` or `builtin`. Variables carry `where`:
  `('g', addr)` for a global (absolute address), `('l', off)` for a local
  or value parameter (offset from the frame pointer), or `('r', off)` for
  a reference: a slot in the frame holding the address of the variable
  (var parameters, unchanged array/record parameters, structured function
  results). Typed constants are variables with `typedconst = True` and,
  when simple, a `value` usable in constant expressions. For-loop control
  variables are `locked` while the loop runs.
* **Scopes**: `self.scopes` is a list of dicts from lowercase key to
  `compiler.Sym`: the system scope (`Compiler.init_system`: predefined types, `true`,
  `false`, built-in routines, `input` and `output`), the `math` scope
  (`Compiler.math_scope`) if the program uses `math`, the global scope and,
  while compiling a routine, its scope. `Compiler.lookup` searches from the
  innermost; `Compiler.use` is the same plus the consistent-case style
  check; `Compiler.declare` reports duplicates and runs the naming checks.
* **`compiler.Ex`**: the result of checking an expression: its `type`, its folded
  constant `const` (or `None`), `vcode` (instructions that push the value;
  for structured types, the address) and `acode` (instructions that push
  the address, for designators). `assignable`, `sym`, `istype` and
  `isproc` complete it. Code is always a Python list of `(op, arg, line)`
  tuples, so expressions are compiled bottom-up by concatenating lists.
* **`Routine`** (in `pasclib/compiler.py`): the context of the routine being
  compiled, `self.rt`: frame allocation (`Routine.alloc`, `frame`,
  `maxframe`), the result symbol, whether the result was set, `inits`
  (initialised locals) and the data used by the teaching checks: the first
  input/output and the first write done, and `uses` and `whole` (how var
  parameters are used, for the "should be a function" warning).
* **`Program`** (in `pasclib/code.py`), the output: `ops`, `args` and
  `lines` (three parallel lists, one entry per instruction), `routines` (a
  `RoutineInfo` per routine; index 0 is the main program), `globsize`,
  `image` (initial contents of global memory), `init_ranges` (the parts of
  the image that must be copied: initialised variables and typed
  constants), `globals` (name, address, type: used by `stack()` and
  pascdb), `warnings` and `uses_math`.
* **`code.RoutineInfo`**: `entry` (pc), `framesize`, `params` (how the VM
  pops arguments into the new frame: `('val', off, mk)`, `('ref', off,
  None)`, `('str', off, maxlen)`, `('copy', off, size)`, in pop order),
  `result` (`('val', off, mk)`, `('str', off, None)` or `('none', ...)`),
  `line`, and `vars` (name, kind, where, type) for `stack()` and pascdb.

### 7.2 Order of work

`compiler.compile_program` runs the indentation check first, then
`Compiler.program`:

1. `uses`: only `math` is accepted.
2. The main program's `code.RoutineInfo` is created (index 0).
3. Unless `-g`, a `var` section before the last routine is an error
   (global variables must come after all routines; constants and types
   may come anywhere).
4. `Compiler.declarations` walks the declarations in order:
   `Compiler.const_decl`, `Compiler.type_section` (resolves a group of types
   with `Compiler.resolve_type`, including forward pointer targets),
   `Compiler.var_decl` and `Compiler.routine`. Each routine is compiled
   completely (its code is appended to `self.code`) when it is reached.
5. The main body is compiled, followed by `PUSH 0; HALT`, and put first.
6. `Compiler.assemble` runs the peephole optimiser, resolves labels to
   pcs, and fills in the `code.Program`.

Then come the limits on structure and anonymous types, errors when enforced,
and the linter (section 11.2).

Labels are pseudo instructions `(LABEL, n, line)`, made with
`Compiler.newlabel`, inside the code lists; jumps carry the label number
until `Compiler.assemble` replaces it with the pc.

### 7.3 Expressions

`Compiler.expr` dispatches to the method `x_` plus the node's class
(`Compiler.x_IntLit`, `Compiler.x_Name`, `Compiler.x_Field`,
`Compiler.x_Index`, `Compiler.x_Deref`, `Compiler.x_Call`,
`Compiler.x_Unary`, `Compiler.x_Binary`, ...). Each returns a `compiler.Ex`.
Constant folding happens as part of checking: `Compiler.fold_int`,
`Compiler.fold_real` and `Compiler.fold_ipow` compute constant results with
fpc's rules (including overflow and range errors at compile time), and a
`compiler.Ex` with `const` set gets `vcode = [PUSH const]`.

* Integer arithmetic is done on 64 bits: `ADD`, `SUB`, `MUL` raise error
  215 when the result does not fit in an int64 (as fpc with `$Q+` on a
  64-bit CPU). Narrowing happens only on stores, with `CHK lo, hi`
  (error 201), and in type casts.
* Reals are Python floats. Single precision is simulated with `SGL`
  (round to single) where fpc would hold a single (`Compiler.is_single`).
* Strings are `bytes` on the operand stack; `CONCAT` cuts at 255.
  Characters are ints, converted with `C2S` when a string is needed
  (`Compiler.str_value`).
* `Compiler.compare` pushes 1 or 0. `and`/`or` on booleans short-circuit
  with `JZK`/`JNZK` (jump keeping the value on the stack if it decides).
* `Compiler.compare_checks` holds teaching checks on comparisons: `x = True`
  style warnings and the error for `ord(c) >= ord('a')`.
* `Compiler.coerce` is assignment compatibility: it returns the code
  that pushes a `compiler.Ex` converted to a type (integer to real, char to string,
  range check of ordinals), or raises fpc's "Incompatible types" error.

### 7.4 Designators, loads and stores

`Compiler.var_code` gives the address code of a variable: `GADDR addr`,
`LADDR off` or, for references, `LDL ('Q', off)` (load the stored
address). `Compiler.load_code` turns an address into a value: `LDG`/
`LDL` directly for globals and locals, `LD mk` otherwise, `LDS` for
strings, and nothing for arrays and records (they are handled by
address). Fields add `ADDI offset`; indexes use `INDEX (lo, hi, elemsize,
check)` (error 201 if out of range); `p^` emits `DEREF`, which checks for
nil (error 216).

`Compiler.s_Assign` and `Compiler.store` emit the store: `STG`/`STL`/`ST mk`
for scalars (after `CHK` when the target is narrower than the value), `STS
maxlen` for strings (truncating), `COPY size` for arrays and records, `STCA`
for char arrays.

### 7.5 Routines and calls

`Compiler.routine` builds the routine's frame. Offsets are assigned in
parameter order, then the result, then locals, then temporaries. How a
parameter is passed:

| Parameter | Frame slot | `params` entry |
|---|---|---|
| `var` parameter | 8-byte address | `ref` |
| value array/record never changed by the routine | 8-byte address | `ref` (see below) |
| value string | `maxlen + 1` bytes | `str` |
| value array/record that may change | its size | `copy` |
| scalar | its size | `val` |

`Compiler.unchanged_params` finds array and record value parameters that the
body never assigns, never passes as a `var` argument and never takes the
address of. Those are passed by reference internally: the meaning is the
same and big arrays are neither copied nor able to overflow the stack.

Functions return scalars and strings through a result slot read by `RET`;
a structured result is written through a hidden reference parameter that
points to a temporary in the caller (`Compiler.call` emits `LADDR tmp; CALL;
LADDR tmp`).

`Compiler.call` checks the arguments (`var` arguments must be assignable and
of the same type, `$V+` for strings) and pushes them in order; the VM pops
them in reverse (`info.params` is reversed for that).

### 7.6 Statements

`Compiler.stmt` dispatches to the method `s_` plus the node's class
(`Compiler.s_If`, `Compiler.s_For`, `Compiler.s_Case`, ...). Temporaries
allocated while compiling a statement are released when it ends.

With `debug=True` (pascdb), every statement but the compound and the empty
ones gets a `LINE (line, col)` instruction (`Compiler.line_op`) in front of
it. In `while` and `repeat` it goes before the condition instead, so the
loop stops there in each iteration; `for` has another one at the end of
each iteration. Each routine and the program get one at their final `end`.

Loops: `while` and `repeat` are the usual test-and-jump patterns; `for`
evaluates the bounds once, stores them in temporaries, locks the
control variable (assigning to it, or passing it as `var`, is an error)
and leaves it with fpc's final value. `for ... in` (`Compiler.s_ForIn`)
iterates over an ordinal type. `case` compiles to a chain of comparisons
(ranges and strings included) with `else`/`otherwise`.

### 7.7 Built-in routines

`Compiler.builtin` compiles every predefined routine. Most become one of:

* `WR (spec, haswidth, hasprec)` and `WRLN` (`Compiler.write_arg`): write a
  value to the file whose address is pushed first; `spec` says how (`('i',)`
  integer, `('r', single)` real, `('c',)`, `('s',)`, `('b',)`,
  `('e', names)`).
* `RD spec` and `RDLN`: read into an address.
* `FN name`: math functions (`sqrt`, `sin`, `trunc`, `round`, ...), with
  fpc's error numbers for invalid arguments, and `random`.
* `SYS name` or `SYS (name, ...)`: `eof`, `eoln`, `assign`, `reset`,
  `rewrite`, `close`, `new`, `dispose`, `setlength`, `val`, `randomize`,
  `stack`, and `wrap`, for casts to a narrower integer.

`ord`, `chr`, `succ`, `pred`, `low`, `high`, `length`, `sqr`, `abs`, `odd`
are mostly folded or open-coded with range checks.

### 7.8 Teaching checks in the compiler

* **I/O in functions** (`Compiler.io`): input/output in a function is an
  error; `write`/`writeln` (directly or through a procedure that only
  writes) is a warning, and output right before `halt` (a `fatal` procedure)
  is ignored. Each routine's `compiler.Sym` records `does_io` and `does_write` so
  calls propagate the property. `compiler.IO_BUILTINS` names the routines that count.
* **"should be a function"**: at the end of `Compiler.routine`, a procedure
  with no I/O and a single `var` parameter whose every use is a whole
  assignment gets a warning.
* **Function result not set**: warning, as in fpc.
* **Naming style** (`Compiler.check_name`, `Compiler.check_case`): only when
  style warnings are on; they add to `self.lints` with `Compiler.style`.
* **Typed constants**: read-only, and usable in constant expressions and
  types (fpc allows neither).
* **Global variables last** (section 7.2).

### 7.9 Peephole optimiser

`Compiler.peephole` fuses common pairs into single instructions, which
matters because each VM instruction costs a Python loop iteration: `PUSH k;
ADD` (or `SUB`) to `ADDK k`, compare-and-jump pairs to `JNEQ`, `JNLT`, ...,
`INDEX; LD` to `LDX`, and `x := x + k` on a global or local scalar to
`INCG`/`INCL` (with the range check folded in). New fusions must keep the
error behaviour identical (same error, same pc for the line number).

## 8. The bytecode

The VM is a stack machine. Operand stack values are Python ints (ordinals,
addresses, pointers), floats (reals) and bytes (strings). Arrays and
records are never on the operand stack: their addresses are. The
instructions are the names in `OPS` (`pasclib/code.py`), each a global of
that module with its number:

| Group | Instructions |
|---|---|
| stack | `NOP`, `PUSH k`, `POP`, `DUP`, `SWAP` |
| addresses | `GADDR a` (push absolute address), `LADDR off` (fp+off), `ADDI k`, `INDEX (lo,hi,size,chk)`, `DEREF` |
| loads/stores | `LDG (mk,a)`, `STG (mk,a)`, `LDL (mk,off)`, `STL (mk,off)`, `LD mk`, `ST mk`, `LDS`, `STS max`, `LDCA (n,zb)`, `STCA n`, `COPY n` |
| integers | `ADD SUB MUL DIV MOD NEG`, `CHK (lo,hi)`, `AND OR XOR NOT BNOT SHL SHR` |
| reals | `FADD FSUB FMUL FDIV FNEG I2F SGL` |
| comparisons | `EQ NE LT LE GT GE` (work for ints, floats and bytes) |
| strings | `CONCAT`, `C2S` |
| jumps | `JMP`, `JZ`, `JNZ`, `JZK`, `JNZK` |
| calls | `CALL r` (routine index), `RET r`, `HALT` |
| run-time library | `FN name`, `WR spec`, `WRLN`, `RD spec`, `RDLN`, `SYS name` |
| fused | `ADDK k`, `LDX`, `JNEQ JNNE JNLT JNLE JNGT JNGE`, `INCG`, `INCL` |
| debugging | `LINE (line,col)`: calls [`vm.hook`][vm.hook] (pascdb only) |

`pasc -S prog.p` prints the code (`Program.disassemble` in
`pasclib/code.py`) with pc, source line, opcode and argument, routine by
routine. It is the quickest way to see what the compiler generates for a
construct.

To add an instruction: append its name to `code.OPS` (the numbering is
automatic), emit it in the compiler, and implement it in the VM: in
`VM.loop` if it is frequent, otherwise in `VM.slow`.

## 9. The virtual machine

### 9.1 Memory

All of the program's data live in one `bytearray`, `vm.mem` (made by `VM` in
`pasclib/vm.py`), so that addresses, pointers, `@x`, garbage and the memory
views behave as in a real machine:

```
0     16        32                 stack               stack_end    len(mem)
| nil | output, | global variables | frames (16 MB by  | heap (grows  |
|     | input   | (prog.globsize)  | default, --stack) | with new)    |
```

* `[0, 16)` is reserved so that address 0 is nil.
* `[16, 24)` and `[24, 32)` hold the handles of `output` and `input`.
* Globals start at 32 and end at `prog.globsize`; the stack starts at the
  next multiple of 16 (`vm.stack`) and has `DEFAULT_STACK` bytes unless
  told otherwise.
* The heap starts at `stack_end` and grows by extending the bytearray
  (`VM.new`, `VM.dispose`). Blocks are rounded up to 8 bytes; freed blocks
  go to per-size free lists (`heap_free`); `heap_live` maps a block to
  (requested size, (line, type name)) for the leak report, `heap_types` to
  its type for pascdb, and `heap_dead` remembers disposed blocks so a
  dangling pointer can be told apart from garbage. Disposing something that
  is not a live block is error 204.

Values are stored little-endian with `struct` (`STRUCTS`, by `mk`).

### 9.2 Random uninitialised memory

Unless `-z`, the VM fills everything that a real program would not
initialise with random bytes: all of global memory except
`init_ranges`, every new frame on `CALL` (and the main frame), and every
block returned by `VM.new`. `VM.garbage` takes slices of a 1 MB random pool
made once from the seed, which keeps it fast and makes `--seed N`
repeatable. With `-z`, memory is zero, as fpc leaves global variables. The
fpc comparison tests use `-z`.

This has nothing to do with the program's own random numbers: those come
from `vm.MT19937`, the generator of fpc's system unit, so `random` gives
the same numbers as with fpc.

### 9.3 Frames and calls

`fp` points at the current frame and `sp` at its end. `CALL r`:

1. reserves 32 bytes at `sp` for the call header (as a real call would
   keep registers there): the return pc at `sp` and the caller's `fp` at
   `sp+8`;
2. the new frame starts at `nfp = sp + 32` and is `r.framesize` long;
   overflowing `stack_end` is error 202; the frame is filled with garbage;
3. arguments are popped into their slots following `r.params`;
4. `(pc, fp, sp, cur)` is pushed on `vm.callstack` (a Python list, used
   for speed and for error reports), and execution continues at
   `r.entry`.

`RET` pushes the function result (from its slot) and restores the saved
registers from `callstack`. The header bytes in memory are only for
display (pascdb's Stack and Memory panes), so they always match what
`callstack` holds.

### 9.4 The interpreter loop

`VM.loop` is a single `while True` with an `if/elif` chain. The most
frequent instructions come first, and everything (`mem`, `stack.append`,
the `struct` functions, opcode numbers) is bound to local variables:
this is the main performance trick of a Python interpreter, and the
reason for the fused instructions. Rare instructions are in
`VM.slow`, which returns the new `(pc, fp, sp)`.

Errors are Python exceptions: `errors.RunError` carries an FPC run-time
error number, `errors.Halt` ends the program. `struct.error` on a store
means a value out of range (201); `IndexError` or `ValueError` means a
bad address (216). The loop saves `self.pc` before re-raising, so the
report can name the line.

### 9.5 Ending a run

`VM.run` maps the outcome to an exit status:

* normal end or `halt(n)`: `n & 0xff`; then the output is flushed, the
  leak report is printed (`debug.leak_report`) and files left open are
  reported (`VM.files_report`);
* `errors.RunError`: the output is flushed and `VM.report` prints
  `Runtime error N at file:line: Name`, the routine and the call chain
  (the last 20 calls). With `uses math`, fpc's sysutils turns errors into
  exceptions, so pasc prints `An unhandled exception occurred at ...`,
  the exception class and message (`errors.EXCEPTIONS`), and exits with 217;
* `RecursionError` (Python) is reported as 202, Ctrl+C exits with 130.

### 9.6 Files

`text` variables hold an index into `vm.files` (0 means "not assigned":
error 102); `VM.file` gets the file. `files[1]` is output and `files[2]` is
input, made by `textio.std_files`. `textio.TextFile` implements a Pascal text file
with the rules of FPC's `rtl/inc/text.inc`: reading numbers skips
blanks and stops at separators, end of file and of line look ahead the same
way, `TextFile.readln` skips to the next line, and output uses a 256-byte
buffer (`textio.BUFSIZE`), so a file that is never closed loses its last partial
buffer, exactly as with fpc. Standard input is read lazily from file
descriptor 0 by `TextFile.fill` (so interactive programs work and pascdb can
feed a pipe); standard output is flushed before reading from input and, on a
terminal, after each write.

The VM warns when a file is opened a second time (`VM.note_open`) and when
files are left open at the end (`VM.files_report`).

### 9.7 Number formatting and conversions

`fmt.real_to_str` reproduces `str_real` from FPC's
`rtl/inc/flt_core.inc`: shortest digits, the default
` d.ddddddddddE+ddd` notation with 17 significant digits for doubles and
fewer for singles, fixed notation with `:w:d`, round half up, and the
aggressive round-up of `...4999` tails that fpc does. `fmt.val_int`,
`fmt.val_real` and `fmt.val_enum` implement `val` and the parsing used when
reading. `fmt.fpc_round`, `fmt.intpower`, `fmt.power` and `fmt.arctan` match
fpc's results.

When output differs from fpc, look first at the RTL sources (installed at
`/usr/local/share/fpcsrc/rtl/inc`: `text.inc`, `flt_core.inc`,
`sstrings.inc`) and add a case to `tests/extra/`.

### 9.8 The hooks

[`vm.hook`][vm.hook] is `None` for pasc. pascdb sets it to `Session.hook`, and the
`LINE` instruction calls it with `pc`, `fp`, `sp` and `(line, col)` before
each statement. It may block (that is how pascdb pauses the program) and may
raise an exception to abandon the run. pasc never emits `LINE`, so it costs
nothing there.

[`vm.ihook`][vm.ihook], also `None` for pasc, is called with `pc`, `fp` and `sp` before
every instruction; pascdb sets it to `Session.ihook` for its *Step
instruction* (stepi). `VM.loop` copies it to a local once, so for pasc it
costs one `is not None` test per instruction (about 2 % of the run time).
`Session.ihook` returns at once unless a stepi asked it to stop. The operand
stack is a local list of the loop; `vm.opstack` refers to it so that pascdb
can show it.

## 10. Debugging aids

* **`stack()`** compiles to `SYS 'stack'` with the level on the operand
  stack and calls `debug.dump_stack`. It walks `vm.callstack` from the current
  routine outwards, printing each routine's variables (`info.vars`:
  parameters, result, locals; for references it follows the stored
  address), then `prog.globals` and the count of live heap blocks.
* In `pasclib/debug.py`, `Formatter` turns a value into one line (level 0);
  `Pretty` prints one line per field or element, deeper with each level.
  `plan` and `runs` compress long arrays: runs of more than `RUN` equal (or
  garbage) elements become `... N more, the same`.
* **Garbage detection** (`Formatter.garbage`, `debug.is_garbage`) is heuristic:
  an ordinal outside its type's range, an invalid enumeration, a string
  longer than its maximum, a pointer that is not nil and not a live heap
  block or a valid address is garbage; a record is garbage when its first
  field is, an array when its first element is.
* **`debug.leak_report`** groups the blocks left in `heap_live` by
  allocation site and type, and prints them on standard error.

## 11. Indentation and style checks

### 11.1 Indentation

`check_indentation` (`pasclib/indent.py`) runs before compiling. Its
`Indent` uses the tokens' positions (tabs expanded to multiples of 8) and
the tree: the statements of a block must be indented more than the line
that opened it and must all start at the same column, and `end`, `else` and
`until` must line up with the line that opened them. Only statements and
keywords that start a line are checked. A violation is a compile error (a
warning with `-R`). `Indent.tabs_warning` returns a warning when lines are
indented with spaces in a file that also indents with tabs.

### 11.2 Style

With style warnings on (unless `-w`), `lint_program` (`pasclib/lint.py`)
runs a list of independent checks over the tree and returns
`(line, col, message)` triples:

| Check | Looks at |
|---|---|
| `lint.lines_check` | line length |
| `lint.size_check`, `lint.body_check` | routine and body sizes, parameter count |
| `lint.duplicates_check` | routines with the same body (`lint.normalized_body`) |
| `lint.repeat_check` | statements, or groups, written several times in a row |
| `lint.boolean_if_check` | `if c then x := true else x := false` |
| `lint.begin_end_check` | bodies without `begin` and `end` |
| `lint.search_loop_check` | a `for` that goes on once it has found something |
| `lint.layout_check` | where `begin`, `end` and `else` go |
| `lint.array_param_checks` | an array and an index, or an array and a count, as parameters |

`walk` (`pasclib/lint.py`) iterates over every node with its parent.

`structure_findings` (`pasclib/lint.py`), with `structure_check` for each
body, counts loops, nesting of loops and of control structures, and ifs in a
row (an `else if` continues its `if` instead of nesting). It and
`anonymous_types`, the ban on types without a name, are special:
`compile_program` (`pasclib/compiler.py`) turns the limits listed in
`LIMITS['enforced']` into a `CompileError`, unless `-L` or `-R`; not
enforced, they are style warnings. The test suites pass `-L` so the course
programs are compared with fpc whatever their structure, and the
`restr_*` cases in `tests/extra/` check that each enforced limit rejects a
program.

Every threshold and on/off switch is in `LIMITS` (`pasclib/limits.py`). At
its end, `apply` (`pasclib/userlimits.py`) overrides them with the user's
`~/.pasclimits` (or the file in `$PASCLIMITS`), lines of `limit: value`; the
test suites set `PASCLIMITS` empty so a local file cannot change their
results. A check reads its entry with `LIMITS.get(name)` and does nothing
when it is `None` or `False`.

To add a style check: add an entry to `LIMITS` with a comment, write a
function in `pasclib/lint.py` that appends to `found`, call it from
`lint_program`, document it in `README.md` and the user guide, and add a
case to `tests/lint/`. Francisco tunes the values in `pasclib/limits.py`
himself; keep them when editing the file.

## 12. pascdb

### 12.1 Architecture

```
browser page (ui.html) --HTTP GET /api/...--> ThreadingHTTPServer (server.py)
        ^                                         |
        |  JSON state with snapshot               | Session.command()
        +-----------------------------------------+
                                                  | threading.Condition
                       VM thread: vm.run() --LINE--> Session.hook() (blocks)
```

`main` (`pascdb.py`) reads and compiles the program, with the `LINE`
instructions, and calls `serve` (`pascdblib/server.py`). `serve` creates a
`Session`, a random 16-hex-digit token and an HTTP server on `127.0.0.1`
(port 0, chosen by the system, unless `--port`), prints the URL
`http://127.0.0.1:PORT/?t=TOKEN` and opens the browser. `make_handler` gives
the class that answers the requests. Every request must carry the token
(otherwise 403), so other users of the machine cannot drive the session.
Ctrl+C or `/api/quit` stops the server.

### 12.2 The session

`Session` (`pascdblib/server.py`) holds the state shared between the HTTP
threads and the VM thread, protected by one `threading.Condition`
(`self.cv`). Every change increments `self.version`, and those another
thread waits for notify it.

* **`Session.start`** builds a fresh `vm.VM` (random memory, as pasc), replaces
  its output with a `server.Sink` that appends to `self.output`, connects
  standard input to a pipe (the page's input line writes to it),
  wraps the input's `TextFile.fill` to know when the program waits for input, sets
  the two hooks, and runs `Session.run` in a daemon thread, with standard
  error going to another `server.Sink`. Restarting creates a new VM; the old thread
  is abandoned by raising `server.Restart` from the hook.
* **`Session.hook`** runs in the VM thread at every `LINE`. In mode *run*
  (Continue) it returns at once unless the line has a breakpoint, and in
  mode *stepi* always. **`Session.ihook`** runs before every instruction and
  counts down `self.icount`, set by a stepi. Both stop in `Session.wait`.
* **`Session.wait`** records the paused position (`self.paused = (pc, fp,
  sp, pos)`), marks the snapshot as stale, and waits on the condition until
  the mode lets the program go on: *step* with a permit (one per Step
  press), *stepi* (one instruction), *run*, or *play* after `self.delay`
  seconds.
* **`Session.command`** handles *step*, *stepi*, *play*, *pause*, *run*,
  *speed*, *break* (toggle a line), *input* (write a line to the pipe),
  *eof* (close the pipe's write end), and *restart*.
* **`Session.state`** is a long poll: it waits up to one second for
  the version to change and returns the status, mode, breakpoints, delay,
  output, pasc's messages and, when paused or finished, the snapshot
  (`snap`). The snapshot is computed lazily, once per pause. When paused it
  also has `machine` (`Session.machine`): `pc`, `fp`, `sp`, the routine, the
  top of the operand stack as text, and whether it stopped at an instruction
  (`atinstr`) or at a line.
* **`Session.code`** gives the bytecode, a row per instruction: line, name,
  argument and bytes in hex. The bytes are how a real machine could store
  it (`server.encode`); pasc's own VM keeps Python values.
* **`Session.close_fd`** closes each pipe end exactly once. A descriptor
  closed twice could already belong to one of the server's sockets; this was
  a real bug.
* When the run ends, `final_snapshot` (`pascdblib/snapshot.py`) describes
  the globals and the heap as they were left, with the last `LINE` reached.

### 12.3 HTTP API

All requests are `GET` with `t=TOKEN`:

| Path | Result |
|---|---|
| `/` | `pascdblib/ui.html` |
| `/api/source` | `{fname, lines}` |
| `/api/code` | `{rows, starts}`: the bytecode, `[line, op, arg, hex]` for each pc, and the routine that starts at a pc |
| `/api/state?since=V` | the state (long poll) |
| `/api/mem?addr=A&len=N` | `{a, hex}`: up to 4096 bytes of memory (`Session.memory`) |
| `/api/step`, `/api/stepi`, `/api/play`, `/api/pause`, `/api/run`, `/api/restart`, `/api/eof` | commands |
| `/api/break?line=N` | toggle a breakpoint |
| `/api/speed?delay=S` | seconds between steps when playing |
| `/api/input?text=...` | send a line to the program |
| `/api/quit` | end pascdb |

`docs/shots.py` and `packaging/smoke_pascdb.py` drive pascdb through this
API, which makes them good examples. Other programs may use it too, so
add to it rather than change what is there.

### 12.4 Snapshots

`snapshot` (`pascdblib/snapshot.py`) returns a dict ready for JSON:

* `line`, `col`: the statement about to run;
* `frames`: one per active call, innermost first, each with `name`,
  `kind`, `routine`, `line`, `fp`, `size`, `vars` (for the Data pane) and
  `slots` (for the Stack pane: address, size, name, kind, hex bytes), and
  `ret` (address of the call header, return pc and line, saved fp);
* `globals` and `gslots`; `heap` (live blocks with address, size, type,
  allocation line and value);
* `files`: the input files with the text around the read position
  (`snapshot.input_files`);
* `regions`: the address ranges of globals, stack, the stack pointer
  (`sp`), the memory used below the heap (`used`, up to the highest `sp`
  seen) and the heap, for the Memory pane.

Values are trees made by `Describer.value`: `{a, s, t, k, ...}`
with `k` one of `scalar`, `str`, `array` (`items` with index labels,
`more`), `record` (`f`), `ptr` (`p`, and `st`: `nil`, `heap`,
`dangling`, `mem` or `garbage`), `file`, or `bad`; `g` marks garbage.
Arrays are cut at `snapshot.MAXELEMS` elements and nesting at
`snapshot.MAXDEPTH` levels.

For var parameters, `snapshot.label_index` maps every (address, type) to a
readable name such as `nube.puntos[2]`, and `snapshot.ref_targets` resolves
what each var parameter refers to. If the argument was itself (part of) a
var parameter of a caller, the target is that parameter, so the page can
draw a chain of arrows that ends at the real variable.

### 12.5 The page

The page (`pascdblib/ui.html`) is one file with no external dependencies:
HTML, CSS and plain JavaScript. The installers ship it as data
(`--add-data`).

* **Layout**: a toolbar; on the left the source (`#source`), the output
  and the input line (`#io`); on the right the tabs Data (`#data`), Stack
  (`#stack`), Memory (`#mem`) and Files (`#files`), each in a `.pane`
  ([`showTab()`][showTab]).
* **Polling**: [`poll()`][poll] loops on the state. When the snapshot changes,
  [`diff()`][diff] computes what changed and [`renderAll()`][renderAll] redraws the visible panes.
  [`renderStatus()`][renderStatus] and [`markSource()`][markSource] update the toolbar status, output and
  current line.
* **Data pane**: [`renderData()`][renderData] builds frames, globals and heap blocks
  with [`varNode()`][varNode] and [`valueNode()`][valueNode]; [`drawArrows()`][drawArrows] draws pointers and
  var-parameter references as SVG paths on `#arrows`, after layout.
  Structures can be collapsed ([`closed`][closed], keyed by path). [`refCopies`][refCopies]
  switches var parameters between arrows and faded copies. Strings
  longer than [`MAXSTR`][MAXSTR] are cut.
* **Stack pane**: [`renderStack()`][renderStack] lists each frame's slots, header
  (return address and saved fp) and bytes, using `frames[].slots` and
  `ret`.
* **Memory pane**: [`renderMem()`][renderMem], one virtual-scrolled hex dump of all the
  memory in use ([`memLayout()`][memLayout], [`drawDump()`][drawDump]), fetched in 4 KB chunks with
  `/api/mem` ([`needChunk()`][needChunk]); bytes above `sp` are dimmed; variables are
  shaded and named; picking an item scrolls to it ([`memScrollTo()`][memScrollTo]).
* **Registers and code**, in the Memory pane when ticked: [`renderMachine()`][renderMachine]
  shows `machine` and the bytecode, built once by [`buildCode()`][buildCode], with the
  instruction at `pc` marked.
* **Files pane**: [`renderFiles()`][renderFiles] shows each input file with what has
  been read dimmed and the next character highlighted.
* **Change highlighting**: [`diff()`][diff] compares the leaves of both
  snapshots (keyed by address and type, [`leaves()`][leaves]), new heap blocks and
  stack slots, and computes byte ranges for the dump; panes scroll to the
  change ([`scrollToChange()`][scrollToChange]).
* **Languages**: interface strings are written in Spanish and passed
  through [`L()`][L], which looks them up in [`EN`][EN] when the language is English
  (`{0}` placeholders). Static texts use `data-t`, `data-tt` (tooltips) and
  `data-tp` (placeholders) attributes, applied by [`applyLang()`][applyLang]. **Any new
  user-visible string must go through [`L()`][L] and get a [`EN`][EN] entry.**
* **Several panes and windows**: Juntos shows several panes side by side
  ([`applyTogether()`][applyTogether], and [`toggleTogether()`][toggleTogether] to choose which). The ⧉ buttons
  open a pane alone with `?view=NAME`. Windows of the same session talk
  through a `BroadcastChannel` named after the token ([`chan`][chan]): the selected
  variable, the language and quitting are shared.
* **Choices kept** in `localStorage`: the language, arrows or copies, the
  panes of Juntos, and whether registers and code show.
* **URL parameters**: `t` (token), `lang` (`es`/`en`), `view` (pop-out),
  `tab` (`data`, `stack`, `mem`, `files`), `together` (`1`, or a list such
  as `data,mem`), `refs` (`copy`/`arrow`), `regs=1`, `code=1`, and `once=1`,
  which renders the current state and stops polling (used for screenshots,
  since headless Chrome would otherwise wait forever for the long poll).

## 13. Semantics decisions and known differences

* Programs get the semantics of the `{$mode objfpc}...` line even when
  the file lacks it (fpc would use its default mode, with 16-bit
  integers).
* Integer arithmetic in 64 bits with overflow checks (215); range checks
  (201) on stores, indexes, `succ`, `pred`, `chr`.
* Real constants exact in single precision are singles (fpc does this),
  which shows in output such as `writeln(5.0/2)`.
* Floating-point division by zero is 200 and invalid operations 207, as
  fpc on x86-64 and Windows; fpc on arm64 macOS says 216.
* Infinite recursion ends with 202 instead of a crash.
* Reading uninitialised or disposed heap memory gives pasc's garbage, not
  fpc's (the course test `64a.ptrint.p` is a known difference).
* Teaching aids that reject programs fpc accepts: global variables before
  routines (unless `-g`), indentation errors, input/output in functions,
  `ord` to compare chars, the enforced limits and anonymous types (unless
  `-L`). With `-R` all of them are warnings.

## 14. Recipes

**Support a new built-in routine.** Add its name to the list in
`Compiler.init_system`; compile it in `Compiler.builtin` (check argument
count and types, emit code, often `SYS (name, ...)` or `FN name`); implement
it in `VM.sys` or `VM.fn`; if it does I/O add it to `IO_BUILTINS`
(`pasclib/compiler.py`); add a `tests/extra/` case and run
`difftest.py -r name` with fpc installed; document it in the subset list of
`README.md`.

**Support a new statement or expression form.** Add a node to
`pasclib/ast.py`; parse it in `pasclib/parser.py`; check and compile it in an
`s_` or `x_` method of `pasclib/compiler.py`; teach `pasclib/indent.py` its
layout if it has a body; let `walk` (`pasclib/lint.py`) see its children;
add tests.

**Change an error message.** Messages are in the compiler
(`Compiler.error` calls), the parser (`Parser.error`), the indentation
checker (`Indent.error`) and `RTE_NAMES` (`pasclib/errors.py`). The lint
tests compare full warning texts (the `.expected` files in `tests/lint/`);
the fpc tests compare only the line of the first compile error.

**Change what pascdb shows.** Data comes from `pascdblib/snapshot.py`;
display is in `pascdblib/ui.html`. Add fields to the snapshot only if the
page cannot compute them. Remember [`L()`][L] and [`EN`][EN] for new strings, and check
pop-out windows and Juntos. Then regenerate the screenshots
(`docs/shots.py`) if the guide's captures change.

**Make pasc faster.** Profile a long program (`python3 -m cProfile
pasc.py prog.p`), look at the code for the hot loop with `-S`, and
consider a fused instruction in `Compiler.peephole` plus its case near the
top of `VM.loop`.

**Debug the VM itself.** `PASC_DEBUG=1` makes Python `IndexError`/`ValueError`
exceptions inside the VM propagate (with a traceback) instead of becoming
error 216.

## 15. Tests

Run them from the checkout, after every change:

```
python3 tests/run_tests.py       # every course program in ../src vs fpc's results
python3 tests/difftest.py        # tests/extra edge cases vs fpc (results cached)
python3 tests/lint_test.py       # tests/lint/X.p vs X.expected (warnings)
python3 tests/features_test.py   # stack(), leaks, random memory, file warnings
python3 packaging/smoke_pascdb.py python3 pascdb.py tests/features/stack1.p
```

* `tests/run_tests.py` runs each `../src/*.p` in a scratch directory (so the
  course files are never touched) with `-g -L -z` and compares output, exit
  status and, for programs fpc rejects, the line of the first error with
  `tests/expected/` (made by `tests/gen_expected.py`, which needs fpc).
  [`KNOWN`][KNOWN] lists the deliberate differences. `RANDOM_MEM=1` runs with random
  memory, which reveals programs that read uninitialised data.
* `tests/difftest.py` compiles the programs in `tests/extra/` with fpc and
  pasc (input from `X.in` if present). fpc's results are cached as JSON
  keyed by the source's SHA-1, so CI runs without fpc; `-r` refreshes.
  `restr_*.p` are programs fpc accepts that pasc must reject; `ext_*.p` use
  pasc extensions and must print `X.out`; `err_*.p` are compile errors.
* `tests/lint_test.py` runs `pasc -c` on each program in `tests/lint/` and
  compares the warnings with its `.expected` file.
* `tests/features_test.py` checks `stack()` output, the leak report, the
  seed and `-z`, the file warnings and the user's limits.
* `packaging/smoke_pascdb.py` starts pascdb without a browser, steps by line
  and by instruction, and checks the state, the bytecode and the output
  through the API.

## 16. Packaging, releases and documentation

* **Local install** (Francisco's Mac): `packaging/install-local.sh`
  copies the checkout to `~/lib/pasc` and writes launchers to `~/bin`. Run it
  after each change.
* **Installers**: `.github/workflows/release.yml` runs on tags `v*` (or
  by hand). Jobs: *test*; *docs* (INSTALAR.pdf from `INSTALAR.md` with
  `packaging/docs/build-pdf.py`; the other two PDFs are the ones in git);
  *windows* (PyInstaller one-dir builds of both programs, then Inno Setup
  with `packaging/windows/pasc.iss`, and a portable zip); *macos*
  (universal2 Python, PyInstaller, `packaging/macos/build-pkg.sh`); *linux*
  (PyInstaller in an old Debian 9 Python container, glibc 2.24, so the build
  runs on old and new distributions, plus `packaging/linux/install.sh`);
  *source* (a zip of the sources); and *release* (publishes everything on
  GitHub). PyInstaller needs `--hidden-import` for modules imported lazily
  (`pasclib/lint.py`, `pasclib/debug.py`, `pasclib/indent.py`) and
  `--add-data` for `pascdblib/ui.html`.
* **Releasing**: set `VERSION` in `pasclib/__init__.py`, commit, tag
  `vX.Y.Z` and push the branch and the tag. Pushing workflow changes
  needs a token with the `workflow` scope (`gh auth git-credential`).
* **Notes**: each change gets a note in `RELNOTES`, the newest first,
  indented by a tab.
* **Documents**: `docs/build.sh` makes this document's and the user guide's
  PDFs with `bin/md2pdf` (`bin/README.md`), the guide's with `-n`, as only
  this document has links to the source. `docs/shots.py`
  takes the pascdb captures in `docs/img/` (its `SHOTS`) of the programs in
  `docs/examples/`.
* **Source links**: write the names of files and Python defs, classes and
  globals in this document as code spans, and `bin/md2pdf` links them. Name
  the file in the same paragraph or table row, or write `Class.method`. The
  JavaScript names and a few others are links written by hand, with their
  targets at the end of the Markdown file. Check the
  links of page N with `mutool run $PLAN9/lib/apdflinks.js design.pdf N`:
  none may be absolute, and each must land on what it names.

[vm.run]: <../pasclib/vm.py:/^def.run[(]/>
[vm.hook]: <../pasclib/vm.py:/self.hook.=/>
[vm.ihook]: <../pasclib/vm.py:/self.ihook.=/>
[showTab]: <../pascdblib/ui.html:/^function.showTab[(]/>
[poll]: <../pascdblib/ui.html:/^async.function.poll[(]/>
[diff]: <../pascdblib/ui.html:/^function.diff[(]/>
[renderAll]: <../pascdblib/ui.html:/^function.renderAll[(]/>
[renderStatus]: <../pascdblib/ui.html:/^function.renderStatus[(]/>
[markSource]: <../pascdblib/ui.html:/^function.markSource[(]/>
[renderData]: <../pascdblib/ui.html:/^function.renderData[(]/>
[varNode]: <../pascdblib/ui.html:/^function.varNode[(]/>
[valueNode]: <../pascdblib/ui.html:/^function.valueNode[(]/>
[drawArrows]: <../pascdblib/ui.html:/^function.drawArrows[(]/>
[closed]: <../pascdblib/ui.html:/^let.*closed.=/>
[refCopies]: <../pascdblib/ui.html:/^let.*refCopies.=/>
[MAXSTR]: <../pascdblib/ui.html:/^const.MAXSTR.=/>
[renderStack]: <../pascdblib/ui.html:/^function.renderStack[(]/>
[renderMem]: <../pascdblib/ui.html:/^function.renderMem[(]/>
[memLayout]: <../pascdblib/ui.html:/^function.memLayout[(]/>
[drawDump]: <../pascdblib/ui.html:/^function.drawDump[(]/>
[needChunk]: <../pascdblib/ui.html:/^function.needChunk[(]/>
[memScrollTo]: <../pascdblib/ui.html:/^function.memScrollTo[(]/>
[renderMachine]: <../pascdblib/ui.html:/^function.renderMachine[(]/>
[buildCode]: <../pascdblib/ui.html:/^function.buildCode[(]/>
[renderFiles]: <../pascdblib/ui.html:/^function.renderFiles[(]/>
[leaves]: <../pascdblib/ui.html:/^function.leaves[(]/>
[scrollToChange]: <../pascdblib/ui.html:/^function.scrollToChange[(]/>
[L]: <../pascdblib/ui.html:/^function.L[(]/>
[EN]: <../pascdblib/ui.html:/^const.EN.=/>
[applyLang]: <../pascdblib/ui.html:/^function.applyLang[(]/>
[applyTogether]: <../pascdblib/ui.html:/^function.applyTogether[(]/>
[toggleTogether]: <../pascdblib/ui.html:/^function.toggleTogether[(]/>
[chan]: <../pascdblib/ui.html:/^const.chan.=/>
[KNOWN]: <../tests/run_tests.py:/^KNOWN.=/>
