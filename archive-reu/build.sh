#!/bin/sh
# requires: 64tass, c1541 (VICE), python3
set -e
cd "$(dirname "$0")"
python3 mkglyphs.py
python3 mklogo.py
W="-q -Wall -Wno-implied-reg -Wno-shadow --cbm-prg -a"
64tass $W matrix.asm -o matrix.prg
64tass $W -Wno-strict-bool -D REU=1 matrix.asm -o matrix-reu.prg
c1541 -format "matrix rain,64" d64 matrix-rain.d64 -write matrix.prg "matrix rain" -list
c1541 -format "matrix rain reu,64" d64 matrix-rain-reu.d64 -write matrix-reu.prg "matrix rain reu" -list
