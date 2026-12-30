# @oberon/arrays

Reads and writes `.npy` files, the files of numbers that `numpy.save` writes and `numpy.load` reads. It moves the numbers between a file and
your arrays, and does no arithmetic with them. Every number keeps all its bits, and a file may be larger than the memory.

`.npy` is the only format of this version.

**Python objects are never read.** NumPy can put them into a `.npy` file, and they are programs that run when they are loaded. This is the
known danger of the format. Such a file gives `Pickled`, and there is no switch for it. Records are not read at all, whatever is in them: a file
of records gives `Unsupported`, also if some of their fields are objects.

**No file made by NumPy or another program has been read yet, and none of them has read ours.** The tests make their files from the description
of the format. If a file from NumPy or Julia is refused or read wrongly, please report it.

```oberon
MODULE Main;
IMPORT Arrays, Arrays.Npy;

PROCEDURE main(): INTEGER;
VAR values: ARRAY 1000 OF REAL; rows, columns, status: INTEGER;
BEGIN
  values[0] := 1.5; values[1] := 2.5; values[2] := -0.5;
  values[3] := 4.0; values[4] := 0.25; values[5] := 8.0;
  ASSERT(Npy.SaveRows("table.npy", values, 2, 3) = Arrays.Ok);

  status := Npy.Load("table.npy", values, rows, columns);
  ASSERT((status = Arrays.Ok) & (rows = 2) & (columns = 3));
  ASSERT(values[1 * columns + 2] = 8.0)                 (* row 1, column 2 *)
RETURN 0
END main;
END Main.
```

By the description of the format, `numpy.load("table.npy")` in Python gives an array of the shape `(2, 3)`. This was not tried.

MATLAB's own `.mat` files are not read or written. CSV is the way there: write each REAL with 17 significant digits, or it may come back changed.

## Install

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/arrays 1.0.0
gritpack add @oberon/stdlib 1.0.0
```

Then put the program above in `src/main.ob` and run it with `oberon run`.

## Whole files

| Call | What the file has |
|---|---|
| `Load`, `LoadIntegers` | Any shape. Row `i`, column `c` is `values[i * columns + c]` |
| `LoadTable` | Rows as long as those of your `ARRAY OF ARRAY OF REAL` |
| `Save`, `SaveIntegers` | One dimension, `(n,)` |
| `SaveRows`, `SaveIntegerRows` | Two dimensions, `(rows, columns)` |
| `SaveTable` | Two dimensions, from an `ARRAY OF ARRAY OF REAL` |

NumPy treats `(n,)` and `(n, 1)` differently: adding a `(3,)` to a `(3, 1)` gives nine numbers. So `Save` writes the first, and `SaveRows` with one
column the second. `Load` gives one column for both. `Open` tells them apart by `shape.dimensions`.

If the array is too small, `Load` gives `TooSmall`, and `rows` and `columns` say what the file has. They do so after every failure, and are 0 if
the file could not be opened. `TooLarge` is another matter: the file is beyond the limits below, and a larger array does not help.

Rows without a number are possible too: `SaveRows(path, values, n, 0)` writes the shape `(n, 0)`.

**Files with complex values are read by a `Reader` only.** The `Load` calls give `WrongKind`: a file of 3 complex values would look just like one with
3 rows and 2 columns.

## Larger than the memory

A `Reader` gives the next rows, as many whole ones as fit into your array. `Seek` goes to any row. A `Writer` takes rows and counts them.
`Create(w, path, kind, columns)` begins a file with two dimensions, like `SaveRows`, and `CreateVector(w, path, kind)` one with one dimension,
like `Save`. `Create` with fewer than 1 column gives `InvalidRange` and touches nothing.

```oberon
MODULE Main;
IMPORT Arrays, Arrays.Npy;

PROCEDURE Fill;
VAR w: Npy.Writer; block: ARRAY 2000 OF REAL; i, k: INTEGER;
BEGIN
  DEFER Npy.Discard(w);                                  (* drops the file if we do not come to Finish *)
  ASSERT(Npy.Create(w, "long.npy", Arrays.Real, 2) = Arrays.Ok);
  FOR k := 0 TO 99 DO
    FOR i := 0 TO 999 DO block[2 * i] := FLT(k); block[2 * i + 1] := FLT(i) END;
    ASSERT(Npy.Write(w, block, 1000) = Arrays.Ok)
  END;
  ASSERT(Npy.Finish(w) = Arrays.Ok)
END Fill;

PROCEDURE Sum(): REAL;
VAR r: Npy.Reader; shape: Arrays.Shape; block: ARRAY 5000 OF REAL; rows, i, status: INTEGER; sum: REAL;
BEGIN
  sum := 0.0; ASSERT(Npy.Open(r, "long.npy", shape) = Arrays.Ok);
  REPEAT
    status := Npy.Read(r, block, rows);                  (* 0 rows unless the status is Ok *)
    FOR i := 0 TO rows - 1 DO sum := sum + block[i * shape.columns] END
  UNTIL status # Arrays.Ok;
  ASSERT((status = Arrays.End) & (Npy.Close(r) = Arrays.Ok))
RETURN sum
END Sum;

PROCEDURE main(): INTEGER;
BEGIN Fill; ASSERT(Sum() = 4950000.0)
RETURN 0
END main;
END Main.
```

`Finish` puts the whole file in place or nothing: another program sees the old file or the new one, and a failure leaves the old one.

- The new file can be read and written only by its owner (mode 0600), whatever the rights of the old one were.
- If the path is a symbolic link, the link is replaced by the file, and what it pointed to stays as it was.
- A program that is killed in between can leave a temporary file beside it.

The other calls that save a file do the same.

## Kinds of numbers

| In the file | Kind | `Read` | `ReadIntegers` | `Create`, `CreateVector` |
|---|---|---|---|---|
| 64 bits | `Real` | every bit | `WrongKind` | yes |
| 32 bits | `Real32` | exact | `WrongKind` | yes, rounds |
| 16 bits | `Real16` | exact | `WrongKind` | no |
| complex | `Complex`, `Complex32` | two REALs, the real part first | `WrongKind` | yes, `Complex32` rounds |
| integers of 8 to 64 bits | `Int8` to `Integer`, `Unsigned8` to `Unsigned64` | if a REAL can hold it | if an INTEGER can hold it | yes |
| true and false | `Boolean` | 1 and 0 | 1 and 0 | yes |

**Nothing is rounded without a word.** Only `Real32` and `Complex32` round, and you ask for them by name when you create the file. They take the
nearest number, and of two equally near ones the even one. A number that is too large for 32 bits gives `Inexact` and is not made infinite.

When reading, a number that cannot be given exactly is `Inexact` too, such as 2^53 + 1 as REAL. `Read` gives the rows in front of it first.

NaNs keep their bits, and so do -0 and the infinities. A NaN written as `Real32` keeps the upper 23 bits of its load.

Complex values count twice in `shape.columns`, but in `Create` you give the number of complex values in a row.

## Shapes and orders

- Both byte orders are read, and both the row order of C and the column order of Fortran. You always get rows. Files are written with the
  lowest byte first and in row order.
- **Reading blocks of a large file in column order jumps much**: each block needs a jump in the file for each column. A
  larger array for `Read` makes fewer jumps.
- With more than two dimensions, a row is all that belongs to one value of the first index, and the last index runs fastest in it. `shape.size` has
  the dimensions.
- A file without a dimension holds a single number: one row, one column.
- Empty arrays are read and written: no rows, or rows with no columns. For `(5, 0)` you get 5 rows and 0 columns.

## Files in a .npz

A `.npz` is a ZIP archive with a `.npy` file for each array. Unpack the entry with a library for ZIP, and give its bytes to `OpenBytes`. The
entry is then in memory as a whole.

## Strangers' files

A file costs no more memory than your array and the fixed size of a `Reader`. Its header may have 65,535 bytes. The sizes that it promises are
compared with the length of the file before a number is read. Rows without columns take no room in a file, so there may be 1,000,000 of them
at most (`MaxEmpty`). `Open` gives:

| Status | When |
|---|---|
| `Pickled` | The values are Python objects |
| `Unsupported` | Text, dates, records whatever is in them, numbers of more than 64 bits, more than 64 dimensions, or a version other than 1.0, 2.0 and 3.0 |
| `WrongFormat` | It does not begin like a `.npy` file |
| `Corrupt` | The header is damaged. A carriage return in it counts as damage, see below |
| `Truncated`, `TrailingData` | There are fewer or more bytes than the header says |
| `TooLarge` | The header is too long, the sizes are more than 63 bits can count, or there are too many rows without columns |
| `NotFound`, `Denied`, `Failed` | The system refused |

**The numbers have no checksum.** If a byte in them changes, you get another number and no error.

**Copy such files as they are, not as text.** A copy as text changes the ends of lines, and with them every number that has the byte 10 in it. It
can leave a carriage return in the header. Python would take that for the end of a line and go on. Here it gives `Corrupt`, because nothing else
may show that the numbers have changed too.

When you write, `StorageFull` says that the disk is full, `Denied` that you may not write there, and `NotFound` that there is no such folder. A
failure of the system can come from `Create`, `CreateVector`, `Write` or `Finish`. If creating fails there is no file to finish, and `Finish` gives
`InvalidState`. After a failed `Write` the file cannot be finished any more: `Finish` gives the same status and drops it.

`InvalidState` says that the call came at the wrong moment: `Open`, `OpenBytes`, `Create` and `CreateVector` need a `Reader` or `Writer` that
is closed, and all other calls one that is open.

`Arrays.Describe` gives a sentence for each status. If the path is a named pipe, `Open` waits until somebody writes into it.

## Running the tests

```sh
git clone https://github.com/frogfishio/oberon-arrays.git
cd oberon-arrays
gritpack sync
oberon run --member tests
oberon run --member examples
sh tests/outside.sh
```

Exit status 0 means that every test passed. A failure names the line that failed. The last command runs the tests that need something from
outside: a limit for the size of a file, links and rights. It works in a new folder for temporary files and removes it. The first one makes a
folder `arrays-tests-1` where you are, or the next number that is free, and removes it when all went well.

## What was checked

Checked on macOS arm64 and Linux x86-64, in debug and optimized builds: on macOS with Oberon 1.4.0 and 1.2.0, on Linux with 1.2.0. No file
from another program was at hand. So the tests have a second writer, made from the description of the format, that shares no code with the
library. What the library reads is compared with the numbers that were given to this writer, and what the library writes is compared with its
file, byte by byte.

- Each of the 65,536 numbers of 16 bits, and 100,000 of 32 bits, many of them at the borders, gave the REAL that a calculation of its own gives.
- Every kind in both byte orders, at the ends of its range, and integers around 2^53 and 2^63 that a REAL can or cannot hold.
- Shapes of 0 to 4 dimensions in both orders, read as a whole and in blocks of many sizes, with each number at its place.
- 10,000 numbers rounded to 32 bits, each compared with its two neighbours, and the largest and smallest ones.
- Files written with one dimension and two, of every kind that is written, compared as said.
- A small file cut at every byte was refused each time. With any other value in any byte of its header, it was refused or gave no more
  numbers than it has.
- Writing with a limit for the size of a file, so that the system refuses the header, a block in the middle or the last one: the call says so,
  the old file stays, and nothing is left beside it. The same if a folder has taken the name of the new file. A folder and a file without the
  rights give `Denied`.
- A file cut while it was open, a refused file opened 12,000 times, the rights of a new file, and a symbolic link at its path.

Not checked: files that another program wrote, other programs reading ours, other systems, a power cut. A disk that is really full: only
that the reason of the system for it gives `StorageFull`.

## More

[LIMITS.md](LIMITS.md) gives the reason for each number in the code, and [CHANGELOG.md](CHANGELOG.md) what changed. The format is described in
[NEP 1](https://numpy.org/neps/nep-0001-npy-format.html). MIT licence.
