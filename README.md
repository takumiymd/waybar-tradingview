# Waybar TradingView Module

A fast, lightweight custom Waybar module written in Go that fetches real-time market data (Crypto, Stocks, Forex, etc.) using the TradingView API. 

## Installation

Clone the repository and build the binary:

```bash
git clone https://github.com/yourusername/waybar-tradingview.git
cd waybar-tradingview
go build -o waybar-tradingview main.go
```

You can test it directly:
```bash
./waybar-tradingview BINANCE:BTCUSDT NASDAQ:AAPL
```

If you want to install it system-wide so it's accessible anywhere:
```bash
sudo mv waybar-tradingview /usr/local/bin/
```


## Waybar Configuration

Add the module to your Waybar configuration file (usually located at `~/.config/waybar/config` or `~/.config/waybar/config.jsonc`).

1. Add it to your module layout:
```jsonc
"modules-right": [
    // ...
    "custom/tradingview"
],
```

2. Define the module properties at the bottom of your configuration file:
```jsonc
"custom/tradingview": {
    // Specify the symbols you want to track separated by spaces
    // Ensure the waybar-tradingview binary is in your PATH, or use its absolute path
    "exec": "waybar-tradingview BINANCE:BTCUSDT NASDAQ:AAPL COINBASE:ETHUSD",
    "return-type": "json",
    "interval": 60, // Refresh every 60 seconds
    "tooltip": true
}
```

## Options

*   **Symbols:** Pass TradingView ticker symbols as arguments (e.g., `NASDAQ:NVDA`, `BINANCE:SOLUSDT`). 
*   **Pango Markup:** By default, the module wraps positive changes in green (`#a3be8c`) and negative changes in red (`#bf616a`) using Waybar's native Pango markup feature. You can disable this by passing `--pango=false`.

## Styling (Optional)

In your `~/.config/waybar/style.css`, you can apply general styling to the entire module.

```css
#custom-tradingview {
    padding: 0 10px;
    font-family: "JetBrains Mono", monospace; /* A monospaced font is recommended for numbers */
    font-size: 13px;
    font-weight: bold;
}
```
