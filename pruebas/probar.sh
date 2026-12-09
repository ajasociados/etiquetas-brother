#!/bin/zsh
set -e
cd "${0:a:h}/.."
swiftc -O -swift-version 5 Nucleo/*.swift pruebas/main.swift -o "${TMPDIR:-/tmp}/etiquetas-pruebas"
"${TMPDIR:-/tmp}/etiquetas-pruebas"
