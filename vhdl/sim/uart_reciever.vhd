library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- UART Receiver (matches uart_transmitter style; no _d/_q buffers)
-- - States: S_IDLE, S_START, S_DATA, S_STOP
-- - Active-low reset RST_N
-- - BAUD_CE clock-enable with half-bit preload on start, full-bit thereafter
-- - LSB-first shifting
entity uart_receiver is
  generic (
    CLK_FQ          : integer := 10000000;  -- Hz
    RX_BAUD         : integer := 115200;    -- bits per second
    RX_WORD_LENGTH  : integer := 8
  );
  port (
    CLK        : in  std_logic;
    RST_N      : in  std_logic;

    RX_SERIAL  : in  std_logic;                                -- UART RX line (idle = '1')
    RX_DV      : out std_logic;                                -- 1-cycle pulse when RX_BYTE valid
    RX_BYTE    : out std_logic_vector(7 downto 0)              -- Received byte (LSB first)
  );
end uart_receiver;

architecture Behavioral of uart_receiver is
  constant CLK_PER_BIT : integer := CLK_FQ / RX_BAUD;

  type RX_SM is (S_IDLE, S_START, S_DATA, S_STOP);
  signal CURRSTATE   : RX_SM;

  signal SHIFT_REG   : std_logic_vector(7 downto 0);
  signal BIT_COUNTER : integer range 0 to (RX_WORD_LENGTH - 1);

  signal COUNTER     : integer range 0 to CLK_PER_BIT;
  signal BAUD_CE     : std_logic;

begin
  process (CLK, RST_N)
  begin
    if RST_N = '0' then
      CURRSTATE   <= S_IDLE;
      SHIFT_REG   <= (others => '0');
      BIT_COUNTER <= 0;
      COUNTER     <= 0;
      BAUD_CE     <= '0';
      RX_DV       <= '0';
      RX_BYTE     <= (others => '0');

    elsif rising_edge(CLK) then
      -- defaults each cycle
      BAUD_CE <= '0';
      RX_DV   <= '0';

      -- Generate BAUD_CE only while receiving (not in IDLE)
      if CURRSTATE /= S_IDLE then
        if COUNTER = 0 then
          BAUD_CE <= '1';
          COUNTER <= CLK_PER_BIT - 1;         -- subsequent ticks are full-bit apart
        else
          COUNTER <= COUNTER - 1;
        end if;
      end if;

      -- FSM
      case CURRSTATE is
        when S_IDLE =>
          BIT_COUNTER <= 0;
          -- Wait for start edge (line goes low)
          if RX_SERIAL = '0' then
            CURRSTATE <= S_START;
            -- preload for half-bit so first BAUD_CE hits mid-start
            COUNTER   <= (CLK_PER_BIT/2);
          end if;

        when S_START =>
          -- On first BAUD_CE (half-bit later), confirm start is still low
          if BAUD_CE = '1' then
            if RX_SERIAL = '0' then
              CURRSTATE   <= S_DATA;
              BIT_COUNTER <= 0;
            else
              -- false start, return to idle
              CURRSTATE   <= S_IDLE;
            end if;
          end if;

        when S_DATA =>
          if BAUD_CE = '1' then
            -- LSB-first: sample and shift right
            SHIFT_REG <= RX_SERIAL & SHIFT_REG(7 downto 1);
            if BIT_COUNTER = (RX_WORD_LENGTH - 1) then
              BIT_COUNTER <= 0;
              CURRSTATE   <= S_STOP;
            else
              BIT_COUNTER <= BIT_COUNTER + 1;
            end if;
          end if;

        when S_STOP =>
          if BAUD_CE = '1' then
            -- Optionally check RX_SERIAL='1' (stop bit)
            RX_BYTE <= SHIFT_REG;
            RX_DV   <= '1';                 -- one-cycle strobe
            CURRSTATE <= S_IDLE;            -- go idle; CE stops next cycle
          end if;
      end case;
    end if;
  end process;
end Behavioral;