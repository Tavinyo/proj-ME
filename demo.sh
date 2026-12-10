#!/bin/bash
# fluxo completo top-down do cofre de senha dinamica (rolling code) no alliance

set -e

# variaveis de ambiente padrao do fluxo
export MBK_IN_LO=vst
export MBK_OUT_LO=vst
export MBK_IN_PH=ap
export MBK_OUT_PH=ap

echo "=== [1/5] sintese logica (vasy -> boom -> boog -> loon) ==="
vasy -V -I vhdl -a cofre
boom -A -d 100 cofre cofre_boom
boog -x 0 cofre_boom cofre_boog
loon -x 0 cofre_boog cofre_loon

echo "=== [2/5] padroes de teste e simulacao (genpat -> asimut) ==="
alliance-genpat -v teste
asimut -b -zd cofre teste res_vbe
asimut cofre_loon teste res_loon

echo "=== [3/5] posicionamento e roteamento do nucleo (ocp -> nero) ==="
loon -x 0 cofre_boog cofre_core
alliance-ocp -rows 6 -ring -ioc cofre cofre_core cofre_core_pos
nero -p cofre_core_pos cofre_core cofre_core_rot
sed 's/cofre_core_rot/cofre_core/g' cofre_core_rot.ap > cofre_core.ap

echo "=== [4/5] extracao fisica e validacao pos-layout (cougar -> asimut) ==="
cougar cofre_core cofre_core_ext
asimut cofre_core_ext teste res_fisico

echo "=== [5/5] montagem do chip completo com pad ring (genlib -> ring) ==="
genlib -v cofre_chip
ring cofre_chip cofre_chip_completo

echo ""
echo "tudo pronto! arquivos principais gerados:"
echo "  - cofre_loon.vst / .xsc    (esquematico otimizado + caminho critico)"
echo "  - res_loon.pat             (simulacao com atrasos tabelados da sxlib)"
echo "  - cofre_core.ap            (layout fisico do nucleo)"
echo "  - cofre_chip_completo.ap   (layout final do chip com pad ring)"

# passa --gui se quiser abrir as ferramentas graficas automaticamente
if [ "$1" = "--gui" ]; then
    xsch -l cofre_loon &
    xpat -l res_loon &
    graal -l cofre_chip_completo &
fi
