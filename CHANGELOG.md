# Changelog

## 1.0.0

- The first version.
- `Arrays.Npy` reads and writes `.npy` files, as a whole or in blocks of rows. There is no other format yet, and no arithmetic.
- Reads REAL of 16, 32 and 64 bits, complex numbers, integers of 8 to 64 bits and booleans, in both byte orders, by rows and by columns.
- `Create` begins a file with rows and columns, `CreateVector` one with one dimension. Neither guesses the shape.
- Never rounds unless it is asked to.
- Python objects are never read.
