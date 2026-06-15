#!/bin/bash

# Configuration directories
CONFIG_DIR="$HOME/.config/waybar-tradingview"
STOCKS_FILE="$CONFIG_DIR/stocks.txt"
POOL_FILE="$CONFIG_DIR/pool.txt"

# Make sure config files exist
mkdir -p "$CONFIG_DIR"
touch "$STOCKS_FILE"
touch "$POOL_FILE"

# Seed default pool if empty
if [[ ! -s "$POOL_FILE" ]]; then
  cat <<'EOF' > "$POOL_FILE"
BINANCE:BTCUSDT
BINANCE:ETHUSDT
BINANCE:SOLUSDT
NASDAQ:AAPL
NASDAQ:MSFT
NASDAQ:GOOGL
NASDAQ:AMZN
NASDAQ:TSLA
NASDAQ:NVDA
NYSE:GME
EOF
fi

# Seed active stocks if empty
if [[ ! -s "$STOCKS_FILE" ]]; then
  cat <<'EOF' > "$STOCKS_FILE"
BINANCE:BTCUSDT
NASDAQ:AAPL
EOF
fi

run_menu() {
  local prompt="$1"
  local options="$2"
  
  if command -v omarchy-launch-walker >/dev/null 2>&1; then
    echo -e "$options" | omarchy-launch-walker --dmenu --width 350 --minheight 100 --maxheight 500 -p "$prompt" 2>/dev/null
  elif command -v walker >/dev/null 2>&1; then
    echo -e "$options" | walker --dmenu --width 350 --minheight 100 --maxheight 500 -p "$prompt" 2>/dev/null
  elif command -v wofi >/dev/null 2>&1; then
    echo -e "$options" | wofi --dmenu -p "$prompt" -w 350 -h 300 2>/dev/null
  else
    zenity --entry --title="$prompt" --text="Select option:"
  fi
}

get_text_input() {
  local prompt="$1"
  local placeholder="$2"
  
  if command -v omarchy-launch-walker >/dev/null 2>&1; then
    echo "" | omarchy-launch-walker --dmenu --inputonly -p "$prompt" 2>/dev/null
  elif command -v walker >/dev/null 2>&1; then
    echo "" | walker --dmenu --inputonly -p "$prompt" 2>/dev/null
  elif command -v zenity >/dev/null 2>&1; then
    zenity --entry --title="$prompt" --text="$prompt" --entry-text="$placeholder" 2>/dev/null
  else
    zenity --entry --title="$prompt" --text="$prompt" --entry-text="$placeholder" 2>/dev/null
  fi
}

show_toggle_menu() {
  while true; do
    local pool=()
    local active=()
    
    if [[ -f "$POOL_FILE" ]]; then
      while IFS= read -r line || [[ -n "$line" ]]; do
        line=$(echo "$line" | xargs)
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        pool+=("$line")
      done < "$POOL_FILE"
    fi
    
    if [[ -f "$STOCKS_FILE" ]]; then
      while IFS= read -r line || [[ -n "$line" ]]; do
        line=$(echo "$line" | xargs)
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        active+=("$line")
      done < "$STOCKS_FILE"
    fi
    
    local toggle_options=""
    for ticker in "${pool[@]}"; do
      local is_active=false
      for act in "${active[@]}"; do
        if [[ "$act" == "$ticker" ]]; then
          is_active=true
          break
        fi
      done
      
      if [[ "$is_active" == "true" ]]; then
        toggle_options="${toggle_options}🟢 [x] $ticker\n"
      else
        toggle_options="${toggle_options}⚫ [ ] $ticker\n"
      fi
    done
    toggle_options="${toggle_options}↩ Back to Main Menu"
    
    local selection
    selection=$(run_menu "Toggle Tickers" "$toggle_options")
    
    if [[ -z "$selection" || "$selection" == "↩ Back to Main Menu" ]]; then
      break
    fi
    
    # Strip symbols
    local selected_ticker
    selected_ticker=$(echo "$selection" | sed -E 's/^[🟢⚫] \[[ x]\] //')
    
    local was_active=false
    if [[ "$selection" =~ "🟢" ]]; then
      was_active=true
    fi
    
    if [[ "$was_active" == "true" ]]; then
      grep -vF "$selected_ticker" "$STOCKS_FILE" > "${STOCKS_FILE}.tmp"
      mv "${STOCKS_FILE}.tmp" "$STOCKS_FILE"
    else
      echo "$selected_ticker" >> "$STOCKS_FILE"
      awk 'NF' "$STOCKS_FILE" | awk '!seen[$0]++' > "${STOCKS_FILE}.tmp"
      mv "${STOCKS_FILE}.tmp" "$STOCKS_FILE"
    fi
    
    pkill -RTMIN+11 waybar || true
  done
}

add_ticker() {
  local input
  input=$(get_text_input "Add Stock Ticker (e.g. NASDAQ:TSLA)" "NASDAQ:TSLA")
  
  if [[ -z "$input" ]]; then
    return
  fi
  
  input=$(echo "$input" | tr '[:lower:]' '[:upper:]' | xargs)
  
  if [[ -n "$input" ]]; then
    echo "$input" >> "$POOL_FILE"
    awk 'NF' "$POOL_FILE" | awk '!seen[$0]++' > "${POOL_FILE}.tmp"
    mv "${POOL_FILE}.tmp" "$POOL_FILE"
    
    echo "$input" >> "$STOCKS_FILE"
    awk 'NF' "$STOCKS_FILE" | awk '!seen[$0]++' > "${STOCKS_FILE}.tmp"
    mv "${STOCKS_FILE}.tmp" "$STOCKS_FILE"
    
    pkill -RTMIN+11 waybar || true
    notify-send "TradingView Module" "Added and activated: $input"
  fi
}

remove_ticker() {
  local pool=()
  if [[ -f "$POOL_FILE" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      line=$(echo "$line" | xargs)
      [[ -z "$line" || "$line" =~ ^# ]] && continue
      pool+=("$line")
    done < "$POOL_FILE"
  fi
  
  local options=""
  for ticker in "${pool[@]}"; do
    options="${options}${ticker}\n"
  done
  options="${options}↩ Back to Main Menu"
  
  local selection
  selection=$(run_menu "Remove Ticker from Pool" "$options")
  
  if [[ -z "$selection" || "$selection" == "↩ Back to Main Menu" ]]; then
    return
  fi
  
  grep -vF "$selection" "$POOL_FILE" > "${POOL_FILE}.tmp"
  mv "${POOL_FILE}.tmp" "$POOL_FILE"
  
  grep -vF "$selection" "$STOCKS_FILE" > "${STOCKS_FILE}.tmp"
  mv "${STOCKS_FILE}.tmp" "$STOCKS_FILE"
  
  pkill -RTMIN+11 waybar || true
  notify-send "TradingView Module" "Removed: $selection"
}

edit_files() {
  if command -v omarchy-launch-editor >/dev/null 2>&1; then
    notify-send "TradingView Module" "Opening stocks file for editing..."
    omarchy-launch-editor "$STOCKS_FILE"
  elif [[ -n "$EDITOR" ]]; then
    $EDITOR "$STOCKS_FILE"
  else
    xdg-open "$STOCKS_FILE"
  fi
}

main_menu() {
  while true; do
    local menu_options="🟢 Toggle Active Tickers\n➕ Add New Ticker\n➖ Remove Ticker from Pool\n📝 Edit Stocks File\n❌ Exit"
    local selection
    selection=$(run_menu "TradingView Stocks" "$menu_options")
    
    case "$selection" in
      *Toggle*)
        show_toggle_menu
        ;;
      *Add*)
        add_ticker
        ;;
      *Remove*)
        remove_ticker
        ;;
      *Edit*)
        edit_files
        break
        ;;
      *Exit*|"")
        break
        ;;
      *)
        break
        ;;
    esac
  done
}

main_menu
