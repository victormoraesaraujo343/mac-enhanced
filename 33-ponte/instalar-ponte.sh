#!/usr/bin/env bash
# Ponte: mouse e teclado entre este aparelho e outro da rede (Lan Mouse por baixo). O outro aparelho
# fica nas quatro bordas: empurrar qualquer borda leva o cursor para lá, e de lá de volta.
# Uso: bash instalar-ponte.sh <nome-do-outro> <ip-do-outro> <impressão SHA-256 do certificado do outro>
#      bash instalar-ponte.sh impressao      -> mostra a impressão deste aparelho (para usar no outro)
#      bash instalar-ponte.sh desfazer
# A firewall precisa liberar UDP 4242 na rede local (você faz: é configuração de segurança).
# Na primeira vez o sistema pede permissão para capturar e controlar mouse e teclado (você aprova).
set -euo pipefail
CONF=~/.config/lan-mouse
HERE=$(cd "$(dirname "$0")" && pwd)
[[ -x ~/.local/bin/lan-mouse-redrix ]] || { echo "falta ~/.local/bin/lan-mouse-redrix (bash compilar-ponte.sh, ou copie de outro aparelho)"; exit 1; }
LM=~/.local/bin/lan-mouse-redrix
EMPURRAO=$(kreadconfig6 --file redrixrc --group Ponte --key Empurrao 2>/dev/null); EMPURRAO=${EMPURRAO:-800}
mkdir -p "$CONF"
if [[ ! -f $CONF/lan-mouse.pem ]]; then   # gera o certificado deste aparelho
  timeout 4 "$LM" --capture-backend dummy --emulation-backend dummy daemon >/dev/null 2>&1 || true
fi
impressao() { openssl x509 -in "$CONF/lan-mouse.pem" -noout -fingerprint -sha256 | cut -d= -f2 | tr 'A-F' 'a-f'; }
case ${1:-} in
  impressao) impressao; exit 0 ;;
  desfazer) for u in redrix-ponte app-de.feschber.LanMouse@redrix redrix-ponte-membrana redrix-ponte-rele; do
              systemctl --user disable --now $u.service 2>/dev/null || true; rm -f ~/.config/systemd/user/$u.service
            done; echo "ponte desligada"; exit 0 ;;
esac
[[ $# -eq 3 ]] || { sed -n 2,8p "$0"; exit 1; }
NOME=$1; IP=$2; IMP=$(tr 'A-F' 'a-f' <<<"$3")
{
  echo "# redrix-visual-mac/33-ponte: $NOME nas quatro bordas"
  echo "port = 4242"
  echo "# empurrão na borda antes de atravessar (Ajustes da ilha › Ponte)"
  echo "push_threshold = $EMPURRAO"
  echo "push_pause_ms = 250"
  echo "push_release_px = 28"
  echo
  echo "[authorized_fingerprints]"
  echo "\"$IMP\" = \"$NOME\""
  for pos in left right top bottom; do
    # sem hostname: o IP basta (com nome, o Lan Mouse tenta resolver "$NOME" na rede a cada tentativa)
    printf '\n[[clients]]\nposition = "%s"\nips = ["%s"]\nactivate_on_startup = true\n' "$pos" "$IP"
  done
} > "$CONF/config.toml"
# membrana (efeito) e relé; precisam do módulo 14-vidro compilado neste aparelho
[[ -d ~/.local/lib/qt6/qml/org/redrix/vidro ]] || bash "$HERE/../14-vidro/compilar.sh" >/dev/null
mkdir -p ~/.local/share/redrix-ponte ~/.config/systemd/user
cp "$HERE/ponte.qml" "$HERE/ponte.py" ~/.local/share/redrix-ponte/
# (o serviço antigo, sem nome de app, sai)
systemctl --user disable --now redrix-ponte.service 2>/dev/null || true; rm -f ~/.config/systemd/user/redrix-ponte.service
for u in app-de.feschber.LanMouse@redrix redrix-ponte-membrana redrix-ponte-rele; do cp "$HERE/$u.service" ~/.config/systemd/user/; done
systemctl --user daemon-reload
for u in redrix-ponte-membrana app-de.feschber.LanMouse@redrix redrix-ponte-rele; do
  systemctl --user enable $u.service >/dev/null; systemctl --user restart $u.service
done
echo "ponte com $NOME ($IP) ligada; impressão deste aparelho: $(impressao)"
