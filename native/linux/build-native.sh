#!/bin/sh
set -eu

mkdir -p .dub/native-linux
g++ -std=c++11 -fPIC \
    -c native/linux/clipboard.cpp \
    $(pkg-config --cflags gtk+-3.0) \
    -o .dub/native-linux/clipboard.o
