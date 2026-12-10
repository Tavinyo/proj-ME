-- cofre de senha dinamica (rolling code) - 4 bits
-- projeto final de introducao a microeletronica - ufpb
-- gustavo antonio sales estevao (tavinyo)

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
    signal lfsr        : std_logic_vector(3 downto 0);
    signal erros       : std_logic_vector(1 downto 0);
    signal aberto_reg  : std_logic;
    signal fb          : std_logic;
    signal senha_atual : std_logic_vector(3 downto 0);
    signal cmp_bits    : std_logic_vector(3 downto 0);
    signal bateu       : std_logic;
    signal travado     : std_logic;
begin
    -- feedback do lfsr (x^4 + x^3 + 1 -> gera 15 estados sem repetir)
    fb <= lfsr(3) xor lfsr(2);

    -- mistura o lfsr com uma chave fixa (0101) pra senha nao sair crua
    senha_atual <= lfsr xor "0101";

    -- compara bit a bit pra ver se a entrada bate com a senha da vez
    cmp_bits <= not (din xor senha_atual);
    bateu    <= cmp_bits(3) and cmp_bits(2) and cmp_bits(1) and cmp_bits(0);

    -- errou 3 vezes (11), trava tudo
    travado <= erros(1) and erros(0);

    -- liga nos pinos de saida
    code <= senha_atual;
    opn  <= aberto_reg;
    lck  <= travado;

    process(clk)
    begin
        if (clk'event and clk = '1') then
            if (rst = '1') then
                -- seed inicial nao-nula (1011 -> primeira senha valida sai 0xE)
                lfsr       <= "1011";
                erros      <= "00";
                aberto_reg <= '0';
            elsif (travado = '0') then
                if (try = '1') then
                    if (bateu = '1') then
                        -- acertou: abre, zera os erros e gira o lfsr pra proxima senha
                        aberto_reg <= '1';
                        erros      <= "00";
                        lfsr       <= lfsr(2 downto 0) & fb;
                    else
                        -- errou: continua fechado e sobe o contador
                        aberto_reg <= '0';
                        if (erros = "00") then
                            erros <= "01";
                        elsif (erros = "01") then
                            erros <= "10";
                        else
                            erros <= "11";
                        end if;
                    end if;
                else
                    aberto_reg <= '0';
                end if;
            else
                -- travado: so volta dando reset mesmo
                aberto_reg <= '0';
            end if;
        end if;
    end process;
end behavioral;
