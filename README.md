# Cofre de Senha Dinâmica (Rolling Code) — 4 Bits

Projeto final de **Introdução à Microeletrônica**, com o Prof. Hugo L. D. de S. Cavalcante.  
**Autor:** Gustavo Antônio Sales Estevão

A ideia aqui foi fazer o fluxo **Top-Down** inteiro de um chip digital de 4 bits: sair do VHDL comportamental, passar pela síntese lógica, gerar o layout físico com **Pad Ring** e validar tudo até bater **0 erros no DRuC** e na simulação pós-layout.

![Chip Completo no Graal](imgs/chip_completo.png)

---

## 1. Por que um *Rolling Code*?

Senha fixa tem um problema óbvio: se alguém descobrir ou interceptar uma vez, entra pra sempre (o famoso *replay attack*).

Pra fugir disso, sistemas reais (tipo chave de carro, portão eletrônico e token de banco) usam **Rolling Code**. A cada acesso válido, um gerador pseudo-aleatório troca a senha automaticamente. Se alguém tentar reutilizar o código antigo, já era: ele não vale mais.

---

## 2. Como o circuito funciona por dentro

O cofre é de 4 bits e tá dividido em quatro blocos principais:

1. **LFSR de 4 bits (Gerador Pseudo-Aleatório):** um registrador de deslocamento usando o polinômio $x^4 + x^3 + 1$ (`fb <= lfsr(3) xor lfsr(2)`). Começando na semente `1011` (`0xB`), ele passa por todos os $2^4 - 1 = 15$ estados possíveis sem repetir e sem nunca travar no `0000`.
2. **Ofuscação com Chave Secreta:** em vez de usar a saída crua do LFSR, o circuito faz um XOR com uma chave fixa interna (`0101` = `0x5`): `senha_atual <= lfsr xor "0101"`. Assim, logo depois do reset, a primeira senha válida sai como `0xE`.
3. **Comparador de 4 bits:** compara a senha digitada (`din`) com `senha_atual` bit a bit (XNOR + AND de 4 entradas, gerando o sinal `bateu`).
4. **Controle e Trava (Contador de Erros de 2 bits):**
   - `try = '1'` e `bateu = '1'`: destrava (`opn = '1'`), zera os erros e já gira o LFSR pra próxima senha.
   - `try = '1'` e `bateu = '0'`: mantém fechado (`opn = '0'`) e sobe o contador de erros (`00` $\rightarrow$ `01` $\rightarrow$ `10` $\rightarrow$ `11`).
   - Bateu 3 erros seguidos (`11`): liga o `lck = '1'` e ignora qualquer tentativa — mesmo se você digitar a senha certa depois. Só volta ao normal com `rst = '1'`.

> **Detalhe de implementação:** o `rst` foi feito **síncrono** (dentro da borda de subida do `clk`) de propósito, pra casar direto com os flip-flops `sff1_x4` da biblioteca `sxlib` do Alliance sem dor de cabeça.

### Pinagem do Chip (13 sinais + 4 alimentação = 17 pads)

| Pino | Direção | Largura | O que faz |
| :--- | :---: | :---: | :--- |
| `clk` | Entrada | 1 bit | Clock global (borda de subida) |
| `rst` | Entrada | 1 bit | Reset síncrono (volta pra seed `0xB` / senha `0xE` e destrava) |
| `try` | Entrada | 1 bit | Manda o cofre validar a senha que tá em `din` |
| `din[3:0]` | Entrada | 4 bits | Senha digitada |
| `code[3:0]` | Saída | 4 bits | Mostra a senha válida atual (sim, num cofre real isso seria péssimo — tá aqui só pra depuração na simulação) |
| `opn` | Saída | 1 bit | Vai pra `1` quando a senha bate |
| `lck` | Saída | 1 bit | Vai pra `1` quando trava após 3 erros seguidos |
| `vdd`, `vss` | Alimentação | 2 pinos | Alimentação do anel interno (núcleo / *core*) |
| `vdde`, `vsse` | Alimentação | 2 pinos | Alimentação do anel externo (*pads* de I/O) |

---

## 3. Fluxo *Top-Down* no Alliance CAD

Tudo foi rodado nas ferramentas open-source do **Alliance CAD**, usando as bibliotecas `sxlib` (células padrão) e `padlib` (pads).

### Etapa 1: Síntese Lógica (`cofre.vhdl` $\rightarrow$ `.vst`)

```bash
export MBK_IN_LO=vst
export MBK_OUT_LO=vst

# 1. Traduz o VHDL comportamental pra equacoes booleanas (.vbe)
vasy -V -I vhdl -a cofre

# 2. Minimiza as equacoes priorizando atraso (-d 100)
boom -A -d 100 cofre cofre_boom

# 3. Mapeia pras celulas da sxlib (.vst) e destaca o caminho critico (-x 0)
boog -x 0 cofre_boom cofre_boog

# 4. Otimiza cargas RC e coloca buffers no caminho critico
loon -x 0 cofre_boog cofre_loon

# 5. Abre o esquematico no xsch (caminho critico em vermelho)
xsch -l cofre_loon
```

![Esquemático pós-loon no xsch](imgs/xsch_cofre_loon.png)

#### `boog` vs `loon`: o `loon` piorou o atraso? (Spoiler: não)

Olhando por cima, o `boog` solta um `Quick estimated` de 1549 ps e dá a impressão de que o `loon` deixou o circuito mais lento. Mas essa estimativa do `boog` é simplificada. Medindo os dois **na mesma régua completa do `loon`**, dá pra ver o ganho real da **bufferização** (trocando inversores por `inv_x4` e jogando `buf_x8` onde o *fan-out* pesava):

| Métrica | Pós-`boog` (`cofre_boog.vst`) | Pós-`loon` (`cofre_loon.vst`) | Diferença |
| :--- | :---: | :---: | :--- |
| **Total de células (`sxlib`)** | 51 | 53 | +2 células |
| **Flip-Flops (`sff1_x4`)** | 7 (36% da área) | 7 (34% da área) | 4 LFSR + 2 erros + 1 `opn` |
| **Área estimada** | $87\,250\,\lambda^2$ | $91\,000\,\lambda^2$ | +4,3% |
| **Pior atraso RC** | 171 ps | **107 ps** | **-37,4%** |
| **Caminho crítico real** | 2857 ps | **2699 ps** (`lfsr 2` $\rightarrow$ `lfsr_0_ins`) | **-5,5% (-158 ps)** |

Com caminho crítico de **2699 ps** (~2,7 ns), o chip aguenta teoricamente mais de **370 MHz**.

---

### Etapa 2: Verificação Lógica e Temporal (`genpat` + `asimut` + `xpat`)

Os testes foram gerados em C (`teste.c`) com clock de **20 ns** (folga de mais de $7\times$ sobre o caminho crítico, pra garantir *settling time* tranquilo), rodando **24 padrões até 158 ns**:

1. **Reset inicial (`rst = 1`):** sobe tudo limpo com `code = 0xE`, `opn = 0`, `lck = 0`.
2. **Acerto 1 (`din = 0xE`):** abre (`opn = 1`) e gira o *Rolling Code* pra `0x2`.
3. **Acerto 2 (`din = 0x2`):** abre de novo (`opn = 1`) e gira pra `0xA`.
4. **Teste de *Replay* (`din = 0x2`):** tenta reutilizar a senha anterior e falha (`opn = 0`, erro 1).
5. **Erros 2 e 3 (`din = 0x0`, `din = 0x5`):** no 3º erro seguido, o cofre trava (`lck = 1`).
6. **Bloqueio ativo (`din = 0xA`):** manda a senha certa, mas continua trancado (`opn = 0`).
7. **Reset final (`rst = 1`):** destrava (`lck = 0`) e volta pra `0xE`.

```bash
# Gera o teste.pat
alliance-genpat -v teste

# Simulacao comportamental sem atraso (-zd)
asimut -b -zd cofre teste res_vbe

# Simulacao estrutural com atrasos reais da sxlib
asimut cofre_loon teste res_loon

# Abre as formas de onda
xpat -l res_loon
```

![Formas de onda no xpat](imgs/xpat_res_loon.png)

---

### Etapa 3: Layout do Núcleo (*Core*) e Validação Pós-Layout

O `cofre.ioc` posiciona os pinos nas bordas do núcleo (`din` na esquerda, `code` na direita, controle e status em cima). Daí o `alliance-ocp` organiza as células em **6 fileiras** ($50\,\lambda$ de altura cada, espelhadas pra compartilhar `vdd`/`vss`) e o `nero` faz o roteamento em `Alu2` (horizontal) e `Alu3` (vertical).

```bash
# Gera o cofre_core.vst com o nome certo do nucleo
loon -x 0 cofre_boog cofre_core

# Posicionamento (6 fileiras) e roteamento automatico
alliance-ocp -rows 6 -ring -ioc cofre cofre_core cofre_core_pos
nero -p cofre_core_pos cofre_core cofre_core_rot

# Corrige o cabecalho interno pra virar cofre_core.ap
sed 's/cofre_core_rot/cofre_core/g' cofre_core_rot.ap > cofre_core.ap

# Extracao fisica e validacao pos-layout no ASIMUT (0 erros)
cougar cofre_core cofre_core_ext
asimut cofre_core_ext teste res_fisico
```

![Layout físico do núcleo](imgs/core_graal.png)

---

### Etapa 4: *Pad Ring* e DRuC

No `cofre_chip.c` (via `genlib`), o `cofre_core` é ligado aos **17 pads** da `padlib`: `pi_sp` nas entradas (com proteção ESD), `po_sp` nas saídas (com transistores largos pra aguentar carga), `pck_sp` no clock e `pvddick_sp`/`pvssick_sp`/`pvddeck_sp`/`pvsseck_sp` nos anéis de alimentação.

> **Gambiarra do bem no `ring`:** como o núcleo ficou bem estreito ($365\,\lambda$), precisei centralizar os pads de alimentação interna (`p_vddick0` e `p_vssick0`) na borda sul do `cofre_chip.rin` (`south (p_vddeck0 p_vddick0 p_vssick0 p_vsseck0)`). Sem isso, as trilhas grossas de $120\,\lambda$ não alinhavam direito com a face sul do núcleo.

```bash
# Compila o netlist estrutural do chip inteiro (core + pads)
genlib -v cofre_chip

# Roteia o Pad Ring e gera o layout final
ring cofre_chip cofre_chip_completo

# Abre no Graal (Tools -> Peek pra ver tudo, Tools -> Druc pra checar regras)
graal -l cofre_chip_completo
```

---

## 4. Números Finais ($\lambda = 1\,\mu\text{m}$)

| Componente | Dimensões ($\lambda$) | Dimensões Físicas | Área Total | Notas |
| :--- | :---: | :---: | :---: | :--- |
| **Núcleo (`cofre_core.ap`)** | $365 \times 300\,\lambda$ | $365\,\mu\text{m} \times 300\,\mu\text{m}$ | $109\,500\,\lambda^2$ ($0{,}11\,\text{mm}^2$) | 6 fileiras $\times$ $50\,\lambda$; tamanho parecido com o ADAC ($390 \times 300\,\lambda$) |
| **Chip Completo (`cofre_chip_completo.ap`)** | $1959 \times 1870\,\lambda$ | $1{,}96\,\text{mm} \times 1{,}87\,\text{mm}$ | $3\,663\,330\,\lambda^2$ ($3{,}66\,\text{mm}^2$) | **0 erros no DRuC** (*No design error*) |

- **Clássico *pad-limited*:** o núcleo lógico ocupa só **~3,0%** do silício; os outros **~97%** são *bonding pads*, buffers de I/O/ESD e anéis de alimentação. Normalíssimo pra ASICs digitais pequenos.
- **Tudo validado:** **0 erros** no `asimut` nos 3 níveis (comportamental `-zd`, pós-síntese `cofre_loon.vst` e pós-layout `cofre_core_ext.vst`) e **0 violações** no `DRuC`.

---

## 5. O que tem no repositório

```text
proj-ME/
├── cofre.vhdl                 # VHDL comportamental do cofre (4 bits)
├── teste.c                    # Gerador de padroes de teste (genpat)
├── cofre.ioc                  # Posicao dos pinos nas bordas do nucleo
├── cofre_chip.c               # Netlist estrutural do chip completo (genlib)
├── cofre_chip.rin             # Posicao dos 17 pads e largura das trilhas (ring)
├── imgs/                      # Prints (xsch, xpat, Graal core e chip completo)
├── slide/                     # Slide para apresentação
└── README.md                  # Este arquivo
```

---

## 6. O que daria pra melhorar numa v2

- **Tirar o `code[3:0]`:** num chip de verdade, expor a senha atual na saída derrota o propósito do cofre — e tirar isso já economiza 4 pads `po_sp`.
- **Aumentar o LFSR:** subir de 4 bits pra 16 ou 32 bits (sair de 15 combinações pra mais de 4 bilhões) e colocar um pino de `load_seed`.
- **Detector de borda no `try`:** evitar que segurar o botão físico por mais de um ciclo de clock dispare várias tentativas seguidas e trave o cofre sem querer.
- **Simulação analógica no SPICE:** extrair capacitâncias parasitas (`cougar -t -ac`) e rodar simulação transiente no SPICE Opus ($V_{DD} = 1{,}8\text{ V}$, BSIM `level=54`).

---

## Como rodar o projeto

### Pré-requisitos
É preciso ter o pacote **Alliance CAD** instalado com as bibliotecas padrão `sxlib` e `padlib` configuradas no ambiente (como na VM padrão da disciplina).

### Execução automática
O script `demo.sh` executa toda a cadeia *Top-Down* do zero — síntese lógica, otimização de atraso, simulação funcional e temporal, posicionamento/roteamento do núcleo, extração física e geração do *Pad Ring*:

```bash
git clone https://github.com/Tavinyo/proj-ME.git
cd proj-ME
chmod +x demo.sh
./demo.sh
```
Para executar todo o fluxo e já abrir as janelas gráficas de visualização ao final:
```bash
./demo.sh --gui
```

---

**Uso de ferramentas de apoio:** Ferramentas de IA generativa foram utilizadas como apoio na revisão de sintaxe (VHDL, genpat e genlib), automação de scripts e organização da documentação. Toda a execução do fluxo Top-Down, depuração de layout, simulação e validação no Alliance CAD foi conduzida e verificada pelo autor.
