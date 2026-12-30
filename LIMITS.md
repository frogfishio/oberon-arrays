# Limits

The reason for each number that stands in the code.

## header
- Value: 65535
- Why: chosen. It is the most that the first version of the format can say. The longest header that is of use here has 64 dimensions and stays
  under 2000 bytes. Longer ones belong to records with many names, which are not read.
- At the limit: a longer header gives `TooLarge`.

## dimensions
- Value: 64
- Why: the most that NumPy allows since version 2; before it was 32. That is what its manual says of NPY_MAXDIMS.
- At the limit: a file with more gives `Unsupported`.

## block
- Value: 32768, 4
- Why: chosen. Files are read and written in blocks of this size, so that the system is not called for each number. It is a part of every
  `Reader` and `Writer`, which often stand on the stack, so it should stay small. Every size of a value (1, 2, 4, 8 and 16 bytes) divides it, so a
  value never lies across two blocks.
  The numbers of a block of rows from a file in column order lie in many places. If four whole columns fit into a block, all of the file is read
  instead of jumping from column to column. That is a choice.
- At the limit: nothing. Larger reads take several blocks.

## empty-rows
- Value: 1000000
- Why: chosen. A row without columns takes no room in a file, so a stranger's file of 128 bytes could promise 9223372036854775807 rows, and a
  program that counts through them would never end. Real empty arrays have the rows that a filter left, or the size that a program prepared.
  A million was taken as enough for these, and a loop of a million rounds comes to its end.
- At the limit: reading more gives `TooLarge`, and writing more gives `InvalidRange`.

## fixed-by-the-format
- Value: 6, 147, 1, 2, 3, 4, 12, 128
- Why: a file begins with the byte 147 and NUMPY, 6 bytes, and two for the version. The versions are 1.0, 2.0 and 3.0. The length of the text
  takes 2 bytes in the first and 4 in the others, so 12 bytes hold the longest beginning. The format asks that the numbers begin at a
  multiple of 64: we write 128, which has room for the largest number of rows and columns. So the header can be written again in
  its place when the rows are counted. The shortest file that this library reads has more than 12 bytes.
- At the limit: another version gives `Unsupported`.

## characters
- Value: 0, 2, 7, 8, 10, 32, 34, 48, 57, 9223372036854775807, 4611686018427387903
- Why: 10 ends the line and 34 is a quotation mark. The words that we know have up to 13 characters, so reading stops after 32, and True and False
  after 8. A kind without an order of bytes, such as `|u1`, has 2 characters behind the first. 9223372036854775807 is the largest INTEGER,
  and a size beyond it cannot be counted. A row that is written may have up to half as many columns, so that twice as many numbers, for complex
  values, can still be counted.
- At the limit: a longer word is none that we know and gives `Corrupt`. A larger size gives `TooLarge`, and when writing `InvalidRange`.

## bits-of-a-real
- Value: 1023, 127, 2047, 52, 53, 29, 23, 11, 8, 10, 5, 60, 63, 9007199254740992, 2139095040, 2143289344, 2147483648
- Why: fixed by IEEE 754. A REAL has 52 bits of fraction and 11 of exponent, beginning at 1023. A number of 32 bits has 23 and 8, and one of 16
  bits has 10 and 5. So 29 bits are cut when writing 32 bits. Up to 2^53 = 9007199254740992 a REAL holds every INTEGER. If more than
  60 bits are to be cut, nothing is left of the number. With 32 bits, 2139095040 (7F800000H) are those of infinity, 2143289344 (7FC00000H) those of
  a NaN, and 2147483648 is the sign.
- At the limit: a finite number that would become infinite gives `Inexact`.

## a-byte
- Value: 8, 16, 24, 32, 64, 256
- Why: 8 bits are a byte with 256 values, and an INTEGER has 64 bits, which are 8 bytes. `Load64` puts them together in one expression. It is
  for REAL and INTEGER with the lowest byte first, the kinds that need nothing but their bits. All others go through `Load`.
- At the limit: does not apply.
