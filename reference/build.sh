#!/bin/sh
# Builds the recorder into reference/build/recorder (macOS, clang).
set -e
cd "$(dirname "$0")"
mkdir -p build
# Every picture, font and sound the game links to, as nothing: the recorder never draws or plays.
{
  echo "namespace GL {"
  sed -n 's/^extern unsigned char \(.*\)\[\];/unsigned char \1[1];/p; s/^extern unsigned int \(.*\);/unsigned int \1 = 0;/p' original/GLResources.h
  echo "}"
} > build/resources.cpp
xcrun clang++ -std=c++17 "${OPT:--O2}" -w -DGL_GAME_NAME=\"Glypha\" -DGL_GAME_VERSION=\"0\" -Ioriginal -o build/recorder recorder.cpp original/GLGame.cpp original/GLRect.cpp build/resources.cpp
