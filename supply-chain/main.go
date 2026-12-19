package main

import (
	"encoding/json"
	"net/http"
	"os"
	"time"
)

type statusResponse struct {
	Status    string    `json:"status"`
	Timestamp time.Time `json:"timestamp"`
	UserUID   int       `json:"uid"`
	Version   string    `json:"version"`
}

func statusHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(statusResponse{
		Status:    "running",
		Timestamp: time.Now(),
		UserUID:   os.Getuid(),
		Version:   "1.0.0",
	})
}

func main() {
	http.HandleFunc("/healthz", statusHandler)
	http.HandleFunc("/api/status", statusHandler)
	_ = http.ListenAndServe(":8080", nil)
}
