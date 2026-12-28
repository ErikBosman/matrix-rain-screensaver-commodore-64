#!/bin/sh
# requires: 64tass, c1541 (VICE), python3
set -e
cd "$(dirname "$0")"
python3 mkglyphs.py
64tass -q -Wall -Wno-implied-reg --cbm-prg -a matrix.asm -o matrix.prg
c1541 -format "matrix rain,64" d64 matrix-rain.d64 -write matrix.prg "matrix rain" -list
