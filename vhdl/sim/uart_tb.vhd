library ieee;
use ieee.std_logic_1164.ALL;
use ieee.numeric_std.all;

entity uart_tb is
end uart_tb;

architecture Behavioral of uart_tb is

  component uart_transmitter is
    generic (
      CLK_FQ         : integer := 10000000;
      TX_BAUD        : integer := 115200;
      TX_WORD_LENGTH : integer := 8
    );
    port (
      CLK       : in  std_logic;
      RST_N     : in  std_logic;
      TX_WORD   : in  std_logic_vector(7 downto 0);
      TX_START  : in  std_logic;
      TX_SERIAL : out std_logic;
      TX_BUSY   : out std_logic
    );
  end component;

  component uart_receiver is
    generic (
      CLK_FQ         : integer := 10000000;
      RX_BAUD        : integer := 115200;
      RX_WORD_LENGTH : integer := 8
    );
    port (
      CLK       : in  std_logic;
      RST_N     : in  std_logic;
      RX_SERIAL : in  std_logic;
      RX_DV     : out std_logic;
      RX_BYTE   : out std_logic_vector(7 downto 0)
    );
  end component;

  signal r_CLOCK     : std_logic := '0';
  signal r_RST_N     : std_logic := '0';
  signal r_TX_START  : std_logic := '0';
  signal r_TX_WORD   : std_logic_vector(7 downto 0) := (others => '0');
  signal w_TX_SERIAL : std_logic;
  signal w_TX_BUSY   : std_logic;

  signal w_RX_DV     : std_logic;
  signal w_RX_BYTE   : std_logic_vector(7 downto 0);

begin

  r_CLOCK <= not r_CLOCK after 50 ns; -- 10 MHz CLK

  UART_TX_INST : uart_transmitter
    generic map (
      CLK_FQ         => 10000000,
      TX_BAUD        => 115200,
      TX_WORD_LENGTH => 8
    )
    port map (
      CLK       => r_CLOCK,
      RST_N     => r_RST_N,
      TX_WORD   => r_TX_WORD,
      TX_START  => r_TX_START,
      TX_SERIAL => w_TX_SERIAL,
      TX_BUSY   => w_TX_BUSY
    );

  UART_RX_INST : uart_receiver
    generic map (
      CLK_FQ         => 10000000,
      RX_BAUD        => 115200,
      RX_WORD_LENGTH => 8
    )
    port map (
      CLK       => r_CLOCK,
      RST_N     => r_RST_N,
      RX_SERIAL => w_TX_SERIAL,
      RX_DV     => w_RX_DV,
      RX_BYTE   => w_RX_BYTE
    );
    
  -- ALL PROCESSES RUN IN PARALLEL
  
  -- Times out if simulation lasts longer than expected
  -- e.g. The tx and rx proc is waiting on a line to
  -- change but it doesn't or is delayed.
  timeout: process
  begin
    wait for 220us;
    report "Simulation ran longer than expected." severity failure;
  end process;
  
  -- Reset
  reset_proc : process
  begin
    r_RST_N <= '0';
    wait for 200 ns;
    r_RST_N <= '1';
    wait;  -- run forever
  end process;

  -- Sends two words to the transmitter,
  -- waits for transmitter busy line to go low
  -- before sending next word.
  tx_proc : process
  begin
    -- Wait for reset line to go high before interacting
    wait until r_RST_N = '1';
    wait until rising_edge(r_CLOCK);

    -- Send Hex AB
    r_TX_WORD  <= X"AB";
    r_TX_START <= '1';
    wait until rising_edge(r_CLOCK);
    r_TX_START <= '0';

    -- Wait for busy line
    wait until w_TX_BUSY = '0';

    -- Send Hex 3F
    r_TX_WORD  <= X"3F";
    r_TX_START <= '1';
    wait until rising_edge(r_CLOCK);
    r_TX_START <= '0';

    wait;
  end process;

  -- Asserts reciever correctly recieves
  -- and constructs words from transmitter
  rx_proc : process
  begin
    -- Wait for reset line to go high before interacting
    wait until r_RST_N = '1';

    -- Wait for first word (HEX AB) and check it
    wait until w_RX_DV = '1';
    assert w_RX_BYTE = X"AB"
      report "Test Failed: First byte incorrect" severity error;

    -- Wait for first word (HEX 3F) and check it
    wait until w_RX_DV = '1';
    assert w_RX_BYTE = X"3F"
      report "Test Failed: Second byte incorrect" severity error;

    report "Transmitter/Receiver test completed successfully" severity note;
    wait for 50us; -- Give the simulation waveform a tail
    std.env.stop(0);
  end process;


end Behavioral;
