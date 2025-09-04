library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
 
entity uart_transmitter is
  generic (
    CLK_FQ : integer := 10000000;
    TX_BAUD : integer := 115200;
    TX_WORD_LENGTH : integer := 8
    );
  Port (
    CLK       : in  std_logic;
    RST_N     : in std_logic;
    
    TX_WORD   : in  std_logic_vector(7 downto 0);
    TX_START : in std_logic;
    TX_SERIAL : out std_logic;
    TX_BUSY : out std_logic
    );
end uart_transmitter;
 
 
architecture Behavioral of uart_transmitter is
 
  constant CLK_PER_BIT : integer := CLK_FQ / TX_BAUD;
  
  type TX_SM is (S_IDLE, S_START, S_DATA, S_STOP);
  signal CURRSTATE : TX_SM; 
  
  signal SHIFT_REG : std_logic_vector(7 downto 0);
  signal COUNTER : integer range 0 to CLK_PER_BIT;
  signal BIT_COUNTER : integer range 0 to (TX_WORD_LENGTH - 1);
  signal BAUD_TICK : std_logic;
   
begin
    process(CLK, RST_N)
    begin
        if RST_N = '0' then
            TX_SERIAL <= '1';
            CURRSTATE <= S_IDLE;
            TX_BUSY <= '0';
            SHIFT_REG <= (others => '0');
            COUNTER <= CLK_PER_BIT;
            BIT_COUNTER <= TX_WORD_LENGTH - 1;
            BAUD_TICK <= '0';
        elsif rising_edge(CLK) then
           if CURRSTATE /= S_IDLE then
             if COUNTER = 1 then
               BAUD_TICK <= '1';
               COUNTER <= CLK_PER_BIT;
               else 
               BAUD_TICK <= '0';
               COUNTER <= COUNTER - 1;
             end if;
           else 
             BAUD_TICK <= '0';
           end if;
           case CURRSTATE is
              when S_IDLE =>
                TX_BUSY <= '0';
                if TX_START = '1' then
                    TX_BUSY <= '1';
                    SHIFT_REG <= TX_WORD;
                    CURRSTATE <= S_START;
                end if;
              when S_START =>
                TX_SERIAL <= '0';
                if (BAUD_TICK = '1') then
                    CURRSTATE <= S_DATA;
                end if;
              when S_DATA =>
                TX_SERIAL <= SHIFT_REG(0);
                if (BAUD_TICK = '1') then
                    BIT_COUNTER <= BIT_COUNTER - 1;
                    SHIFT_REG <= '0' & SHIFT_REG(7 downto 1);
                    if (BIT_COUNTER = 0) then
                        BIT_COUNTER <= TX_WORD_LENGTH - 1;
                        CURRSTATE <= S_STOP;
                    end if;
                end if;
              when S_STOP =>
                TX_SERIAL <= '1';
                if (BAUD_TICK = '1') then
                    CURRSTATE <= S_IDLE;
                end if;
           end case;
        end if;
    end process;
end Behavioral;