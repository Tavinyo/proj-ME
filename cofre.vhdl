library ieee;
use ieee.std_logic_1164.all;

entity cofre is
    port (
        clk  : in  std_logic;
        rst  : in  std_logic;
        try  : in  std_logic;
        din  : in  std_logic_vector(3 downto 0);
        code : out std_logic_vector(3 downto 0);
        opn  : out std_logic;
        lck  : out std_logic;
        vdd  : in  std_logic;
        vss  : in  std_logic
    );
end cofre;

architecture behavioral of cofre is
    signal lfsr     : std_logic_vector(3 downto 0);
    signal err_cnt  : std_logic_vector(1 downto 0);
    signal opn_reg  : std_logic;
    signal fb       : std_logic;
    signal expected : std_logic_vector(3 downto 0);
    signal eq_bits  : std_logic_vector(3 downto 0);
    signal match    : std_logic;
    signal locked   : std_logic;
begin
    -- Realimentacao linear do LFSR (polinomio x^4 + x^3 + 1: 15 estados sem repetir)
    fb <= lfsr(3) xor lfsr(2);

    -- Mistura o LFSR com uma chave secreta interna fixa ("0101" = 0x5)
    expected <= lfsr xor "0101";

    -- Comparador de 4 bits (match = '1' somente se din == expected)
    eq_bits <= not (din xor expected);
    match   <= eq_bits(3) and eq_bits(2) and eq_bits(1) and eq_bits(0);

    -- Trava o cofre ao atingir 3 erros seguidos ("11")
    locked <= err_cnt(1) and err_cnt(0);

    -- Saidas do chip
    code <= expected;
    opn  <= opn_reg;
    lck  <= locked;

    process(clk)
    begin
        if (clk'event and clk = '1') then
            if (rst = '1') then
                lfsr    <= "1011"; -- Semente inicial (0xB) -> 1a senha valida = 0xE
                err_cnt <= "00";
                opn_reg <= '0';
            elsif (locked = '0') then
                if (try = '1') then
                    if (match = '1') then
                        -- Senha correta: abre o cofre, zera erros e avanca o Rolling Code
                        opn_reg <= '1';
                        err_cnt <= "00";
                        lfsr    <= lfsr(2 downto 0) & fb;
                    else
                        -- Senha incorreta: mantem fechado e incrementa contador de erros
                        opn_reg <= '0';
                        if (err_cnt = "00") then
                            err_cnt <= "01";
                        elsif (err_cnt = "01") then
                            err_cnt <= "10";
                        else
                            err_cnt <= "11";
                        end if;
                    end if;
                else
                    opn_reg <= '0';
                end if;
            else
                -- Cofre travado: ignora tentativas ate receber rst
                opn_reg <= '0';
            end if;
        end if;
    end process;
end behavioral;
