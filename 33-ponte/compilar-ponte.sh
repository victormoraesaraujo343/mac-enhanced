#!/usr/bin/env bash
# Compila o Lan Mouse 0.11.0 com o empurrão (empurrao.patch: segurar na borda até empurrar o
# bastante, com o progresso para a faixa de vidro) e instala em ~/.local/bin/lan-mouse-redrix.
# O lan-mouse do sistema fica intacto. Precisa de cargo; num aparelho sem cargo, copie o binário.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=~/.cache/redrix-ponte/lan-mouse
if [[ ! -d $SRC/.git ]]; then
  mkdir -p "$(dirname "$SRC")"
  git clone -q --depth 1 --branch v0.11.0 https://github.com/feschber/lan-mouse.git "$SRC"
fi
cd "$SRC"
git checkout -q -- . && git apply "$HERE/empurrao.patch"
cargo build --release
install -Dm755 target/release/lan-mouse ~/.local/bin/lan-mouse-redrix
echo "instalado em ~/.local/bin/lan-mouse-redrix"
