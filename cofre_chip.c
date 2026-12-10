// chip completo do cofre de senha dinamica (core + pad ring)

#include <genlib.h>

#define POWER "vdde", "vdd", "vsse", "vss", NULL

int main(void) {
    int i;

    GENLIB_DEF_LOFIG("cofre_chip");

    // pinos externos do chip
    GENLIB_LOCON("clk",       IN,  "clk");
    GENLIB_LOCON("rst",       IN,  "rst");
    GENLIB_LOCON("try",       IN,  "try");
    GENLIB_LOCON("din[3:0]",  IN,  "din[3:0]");
    GENLIB_LOCON("code[3:0]", OUT, "code[3:0]");
    GENLIB_LOCON("opn",       OUT, "opn");
    GENLIB_LOCON("lck",       OUT, "lck");
    GENLIB_LOCON("vdd",       IN,  "vdd");
    GENLIB_LOCON("vss",       IN,  "vss");
    GENLIB_LOCON("vdde",      IN,  "vdde");
    GENLIB_LOCON("vsse",      IN,  "vsse");

    // instancia do nucleo (core)
    GENLIB_LOINSE("cofre_core", "core",
        "clk => ckc",
        "rst => rsti",
        "try => tryi",
        "din[3:0] => dini[3:0]",
        "code[3:0] => codei[3:0]",
        "opn => opni",
        "lck => lcki",
        "vdd => vdd",
        "vss => vss",
        NULL);

    // pads dos vetores de entrada (din) e saida (code)
    for (i = 0; i < 4; i++) {
        GENLIB_LOINS("pi_sp", GENLIB_NAME("p_din%d", i),
            GENLIB_ELM("din", i), GENLIB_ELM("dini", i), "cki", POWER);
        GENLIB_LOINS("po_sp", GENLIB_NAME("p_code%d", i),
            GENLIB_ELM("codei", i), GENLIB_ELM("code", i), "cki", POWER);
    }

    // pads de controle e status
    GENLIB_LOINS("pi_sp", "p_rst", "rst",  "rsti", "cki", POWER);
    GENLIB_LOINS("pi_sp", "p_try", "try",  "tryi", "cki", POWER);
    GENLIB_LOINS("po_sp", "p_opn", "opni", "opn",  "cki", POWER);
    GENLIB_LOINS("po_sp", "p_lck", "lcki", "lck",  "cki", POWER);

    // pad de clock e pads de alimentacao (aneis interno e externo)
    GENLIB_LOINS("pck_sp",     "p_clk",     "clk", "cki", POWER);
    GENLIB_LOINS("pvddick_sp", "p_vddick0", "ckc", "cki", POWER);
    GENLIB_LOINS("pvssick_sp", "p_vssick0", "ckc", "cki", POWER);
    GENLIB_LOINS("pvddeck_sp", "p_vddeck0", "ckc", "cki", POWER);
    GENLIB_LOINS("pvsseck_sp", "p_vsseck0", "ckc", "cki", POWER);

    GENLIB_SAVE_LOFIG();
    return 0;
}
