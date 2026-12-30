# What remains

- Read files made by NumPy, Julia and others, and let them read ours. No foreign file was read yet, and none of ours by them.
- `Arrays.Mat4` for MATLAB files of level 4: needs the description of the format.
- Reading by columns, once somebody needs it.
- The other kinds and orders go through the general way, byte by byte.
- Tests for a seek that fails, a file that fails to close, and a disk that is really full. Nothing here can bring them about.
