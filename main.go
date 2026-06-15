package main

import (
	"bufio"
	"bytes"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
)

// TradingView payload
type ScanRequest struct {
	Symbols ScanSymbols `json:"symbols"`
	Columns []string    `json:"columns"`
}

type ScanQuery struct {
	Types []string `json:"types"`
}

type ScanSymbols struct {
	Tickers []string  `json:"tickers"`
	Query   ScanQuery `json:"query"`
}

type ScanResponse struct {
	TotalCount int `json:"totalCount"`
	Data       []struct {
		S string    `json:"s"`
		D []float64 `json:"d"`
	} `json:"data"`
}

// Waybar output
type WaybarOutput struct {
	Text    string `json:"text"`
	Tooltip string `json:"tooltip"`
	Class   string `json:"class"`
}

func main() {
	pango := flag.Bool("pango", true, "Use Pango markup for colors")
	configPath := flag.String("config", "", "Path to the config file containing symbols")
	flag.Parse()

	symbols := flag.Args()
	if len(symbols) == 0 {
		var err error
		symbols, err = loadSymbols(*configPath)
		if err != nil || len(symbols) == 0 {
			symbols = []string{"BINANCE:BTCUSDT", "NASDAQ:AAPL"}
		}
	}

	reqBody := ScanRequest{
		Symbols: ScanSymbols{
			Tickers: symbols,
			Query: ScanQuery{
				Types: []string{},
			},
		},
		Columns: []string{"close", "change"},
	}

	bodyBytes, err := json.Marshal(reqBody)
	if err != nil {
		printErrorAndExit("Failed to marshal request", err)
	}

	resp, err := http.Post("https://scanner.tradingview.com/global/scan", "application/json", bytes.NewBuffer(bodyBytes))
	if err != nil {
		printErrorAndExit("Failed to fetch data", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != 200 {
		bodyStr, _ := io.ReadAll(resp.Body)
		printErrorAndExit(fmt.Sprintf("API returned status %d: %s", resp.StatusCode, string(bodyStr)), nil)
	}

	var scanResp ScanResponse
	if err := json.NewDecoder(resp.Body).Decode(&scanResp); err != nil {
		printErrorAndExit("Failed to decode response", err)
	}

	// Order is not guaranteed in the response, so let's map them
	dataMap := make(map[string][]float64)
	for _, d := range scanResp.Data {
		dataMap[d.S] = d.D
	}

	var texts []string
	var tooltips []string

	for _, sym := range symbols {
		d, ok := dataMap[sym]
		if !ok || len(d) < 2 {
			continue
		}

		price := d[0]
		change := d[1]

		shortSym := sym
		if idx := strings.Index(sym, ":"); idx != -1 {
			shortSym = sym[idx+1:]
		}

		// Formatting
		icon := " "
		color := ""
		if change > 0 {
			icon = "▲"
			color = "#a3be8c" // green
		} else if change < 0 {
			icon = "▼"
			color = "#bf616a" // red
		} else {
			icon = "−"
			color = "#ebcb8b" // yellow
		}

		textStr := fmt.Sprintf("%s %s %.2f (%.2f%%)", shortSym, icon, price, change)
		tooltipStr := fmt.Sprintf("%s: %.2f (%.2f%%)", sym, price, change)

		if *pango {
			textStr = fmt.Sprintf("<span color='%s'>%s</span>", color, textStr)
		}

		texts = append(texts, textStr)
		tooltips = append(tooltips, tooltipStr)
	}

	out := WaybarOutput{
		Text:    strings.Join(texts, "  "),
		Tooltip: strings.Join(tooltips, "\n"),
		Class:   "tradingview",
	}

	outBytes, _ := json.Marshal(out)
	fmt.Println(string(outBytes))
}

func printErrorAndExit(msg string, err error) {
	errStr := msg
	if err != nil {
		errStr += ": " + err.Error()
	}
	out := WaybarOutput{
		Text:    "TV Error",
		Tooltip: errStr,
		Class:   "error",
	}
	outBytes, _ := json.Marshal(out)
	fmt.Println(string(outBytes))
	os.Exit(0)
}

func loadSymbols(configPath string) ([]string, error) {
	if configPath == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return nil, err
		}
		configPath = filepath.Join(home, ".config", "waybar-tradingview", "stocks.txt")
	}

	file, err := os.Open(configPath)
	if err != nil {
		return nil, err
	}
	defer file.Close()

	var symbols []string
	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line != "" && !strings.HasPrefix(line, "#") {
			symbols = append(symbols, line)
		}
	}
	return symbols, scanner.Err()
}
