#!/bin/sh
cd "$(dirname "$0")" && echo "Apri localhost:8080 in Safari" && python3 -m http.server 8080
