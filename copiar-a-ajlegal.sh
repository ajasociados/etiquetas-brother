#!/bin/zsh
# Copia a AJ Legal (iPhone) lo que comparten las dos apps. Cambiar siempre aquí y volver a copiar.
set -e
cd "${0:a:h}"
d="../Abogados/AJLegal/iOS/App/Etiquetas"
mkdir -p "$d"
cp Nucleo/Formatos.swift Nucleo/Trabajo.swift iOS/App/Etiqueta.swift iOS/App/Impresora.swift "$d/"
