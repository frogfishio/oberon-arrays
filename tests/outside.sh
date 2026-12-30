#!/bin/sh
# outside.sh [PROGRAM]: the tests that need something from outside of a program: a limit for the size of a file, folders, links and rights.
# PROGRAM is the built test program. Without it, it is built here. All files are in one new folder, which is removed at the end.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
program=${1-}
case $program in ''|/*) ;; *) program=$(pwd)/$program ;; esac
work=$(mktemp -d "${TMPDIR:-/tmp}/arrays-outside.XXXXXX")
clean() { chmod -R u+rwx "$work" 2>/dev/null || :; rm -rf "$work"; }
trap clean EXIT; trap 'exit 1' HUP INT TERM
if [ -z "$program" ]; then program=$work/program; (cd "$here" && oberon build --quiet --member tests -o "$program"); fi

leaks=
fail() { echo "outside.sh: $1" >&2; exit 1; }

# Run a step in the folder where we are. LIMIT is for the size of a file, in blocks of 512 or 1024 bytes as the shell counts, or "-". The signal
# for too large a file is turned off, so that the system refuses to write more. What the program says goes through a pipe, which has no limit.
step() { # LIMIT NAME
  said=$({ if [ "$1" != - ]; then trap '' XFSZ; ulimit -f "$1"; fi; exec "$program" "$2"; } 2>&1) || { printf '%s\n' "$said" >&2; fail "step $2 failed"; }
  case $said in *live_records=[1-9]*) leaks="$leaks $2" ;; esac
}
only() { [ "$(ls -A)" = "$1" ] || fail "after $2 the folder holds something else than $1"; }
mode() { case $(ls -ld "$1") in "$2"*) ;; *) fail "after $3 the rights of $1 are not $2" ;; esac; }

# Writing that the system refuses: the old file stays, and nothing is left beside it.
mkdir "$work/full"; cd "$work/full"; step - save-one; only f.npy save-one
for name in create write write-integers finish save save-integers save-table; do
  limit=8; [ $name != create ] || limit=0
  step $limit $name; only f.npy $name; step - load-one
done

# A wrong call does not touch the disk.
mkdir "$work/refused"; cd "$work/refused"; step - save-one
for name in refuse-columns refuse-kind; do step - $name; only f.npy $name; step - load-one; done

# A folder gets the name of the new file while that is written.
mkdir "$work/taken"; cd "$work/taken"; step - name-taken; only f.npy name-taken; [ -d f.npy ] || fail "the folder is gone"

# The new file is for its owner alone, whatever the old one was.
umask 0; mkdir "$work/rights"; cd "$work/rights"; : >f.npy; chmod 666 f.npy; mode f.npy -rw-rw-rw- chmod; step - save-one; mode f.npy -rw------- save-one

# It takes the place of a link, and what the link led to stays as it was.
mkdir "$work/link"; cd "$work/link"; echo old >behind; chmod 644 behind; ln -s behind f.npy
step - discard; [ -L f.npy ] || fail "discard took the link away"
step - replace; [ ! -L f.npy ] || fail "the link is still there"
mode f.npy -rw------- replace; mode behind -rw-r--r-- replace; [ "$(cat behind)" = old ] || fail "replace changed what the link led to"; step - load-one

# Without the rights. The administrator of a system has them all, so for him this is left out.
mkdir "$work/shut"; cd "$work/shut"; step - save-one; chmod 000 f.npy; chmod 500 .
if [ -w . ]; then echo "left out, as this user may do everything: a file and a folder without the rights"
else step - no-right-to-read; step - no-right-to-write
fi
[ -z "$leaks" ] || fail "these steps leave records in memory:$leaks"
cd /; echo "ok"
