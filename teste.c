// padroes de teste pro cofre de senha dinamica (rolling code)

#include <stdio.h>
#include "genpat.h"

int tempo = 0;

char *inttostr(int inteiro) {
    char *str;
    str = (char *) mbkalloc(32 * sizeof(char));
    sprintf(str, "%d", inteiro);
    return str;
}

// cada ciclo tem 20 ns (muito acima dos ~2.7 ns do caminho critico)
// muda entradas com clk=0, sobe clk em +10 ns, checa saidas em +18 ns
void ciclo(char *rst, char *try_s, char *din,
           char *exp_code, char *exp_opn, char *exp_lck) {
    AFFECT(inttostr(tempo), "clk", "0b0");
    AFFECT(inttostr(tempo), "rst", rst);
    AFFECT(inttostr(tempo), "try", try_s);
    AFFECT(inttostr(tempo), "din", din);
    AFFECT(inttostr(tempo), "code", "0x*");
    AFFECT(inttostr(tempo), "opn", "0b*");
    AFFECT(inttostr(tempo), "lck", "0b*");

    tempo += 10;
    AFFECT(inttostr(tempo), "clk", "0b1");

    tempo += 8;
    AFFECT(inttostr(tempo), "code", exp_code);
    AFFECT(inttostr(tempo), "opn", exp_opn);
    AFFECT(inttostr(tempo), "lck", exp_lck);

    tempo += 2;
}

int main(void) {
    DEF_GENPAT("teste");
    SETTUNIT("ns");

    DECLAR("clk",  ":2", "B", IN,  "",           "");
    DECLAR("rst",  ":2", "B", IN,  "",           "");
    DECLAR("try",  ":2", "B", IN,  "",           "");
    DECLAR("din",  ":2", "X", IN,  "3 downto 0", "");
    DECLAR("code", ":2", "X", OUT, "3 downto 0", "");
    DECLAR("opn",  ":2", "B", OUT, "",           "");
    DECLAR("lck",  ":2", "B", OUT, "",           "");
    DECLAR("vdd",  ":2", "B", IN,  "",           "");
    DECLAR("vss",  ":2", "B", IN,  "",           "");

    // alimentacao ligada desde t=0
    AFFECT("0", "vdd", "0b1");
    AFFECT("0", "vss", "0b0");

    // 1. reset inicial -> lfsr=0xB, 1a senha valida = 0xB xor 0x5 = 0xE
    LABEL("reset_inicial");
    ciclo("0b1", "0b0", "0x0", "0xE", "0b0", "0b0");

    // 2. acerta a 1a senha (0xE) -> abre e gira rolling code pra 0x2
    LABEL("acerto_1");
    ciclo("0b0", "0b1", "0xE", "0x2", "0b1", "0b0");

    // 3. acerta a 2a senha (0x2) -> abre e gira rolling code pra 0xA
    LABEL("acerto_2");
    ciclo("0b0", "0b1", "0x2", "0xA", "0b1", "0b0");

    // 4. ataque de replay: tenta reusar 0x2 (antiga) -> falha (erro 1)
    LABEL("replay_erro_1");
    ciclo("0b0", "0b1", "0x2", "0xA", "0b0", "0b0");

    // 5. segunda senha errada (0x0) -> falha (erro 2)
    LABEL("erro_2");
    ciclo("0b0", "0b1", "0x0", "0xA", "0b0", "0b0");

    // 6. terceira senha errada (0x5) -> falha e trava o cofre (lck=1)
    LABEL("erro_3_trava");
    ciclo("0b0", "0b1", "0x5", "0xA", "0b0", "0b1");

    // 7. tenta abrir com a senha certa (0xA) estando travado -> bloqueado!
    LABEL("bloqueado");
    ciclo("0b0", "0b1", "0xA", "0xA", "0b0", "0b1");

    // 8. reset final -> destrava e volta pra seed inicial (0xE)
    LABEL("reset_final");
    ciclo("0b1", "0b0", "0x0", "0xE", "0b0", "0b0");

    SAV_GENPAT();
    return 0;
}
