package gateway

import (
	"encoding/json"
	"fmt"
	"io"
	"log"
	"log/slog"
	"net/http"
	"time"

	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/notificacao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/promocao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/ranking"
)

func (g *gateway) newHTTPServer(httpPort int) *http.Server {
	httpServer := &http.Server{
		Addr:              fmt.Sprintf(":%d", httpPort),
		Handler:           g.route(),
		ReadHeaderTimeout: 10 * time.Second,
	}

	return httpServer
}

func (g *gateway) route() http.Handler {
	mux := http.NewServeMux()

	mux.HandleFunc("GET /health", g.handleGetHealth())
	mux.HandleFunc("POST /deal", g.handleAddDeal())
	mux.HandleFunc("GET /deals", g.handleListDeals())
	mux.HandleFunc("POST /deal/vote", g.handleVoteDeal())
	mux.HandleFunc("POST /store", g.handleUpdateStoreEmail())
	mux.HandleFunc("GET /notifications", g.handleNotifications())
	mux.HandleFunc("POST /client/category/{category}", g.handleAddCategory())
	mux.HandleFunc("DELETE /client/category/{category}", g.handleRemoveCategory())

	return mux
}

func (g *gateway) handleUpdateStoreEmail() http.HandlerFunc {
	type responseBody struct {
		Success bool `json:"success"`
	}

	return func(w http.ResponseWriter, r *http.Request) {
		reqBody, err := decode[notificacao.Store](r)
		if err != nil {
			http.Error(w, "failed to decode req: "+err.Error(), http.StatusInternalServerError)
			return
		}

		if reqBody.Email == "" {
			http.Error(w, "invalid email", http.StatusBadRequest)
		}
		if reqBody.ID == "" {
			http.Error(w, "invalid id", http.StatusBadRequest)
		}

		if err := g.registerStore(reqBody); err != nil {
			http.Error(w, "failed to register store: "+err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleAddCategory() http.HandlerFunc {
	type responseBody struct {
		Success bool `json:"success"`
	}

	return func(w http.ResponseWriter, r *http.Request) {
		clientID := r.Header.Get("client-id")
		category := r.PathValue("category")
		// TODO: error treatment
		if err := g.addCategoryToClient(clientID, category); err != nil {
			http.Error(w, "failed to add category: "+err.Error(), http.StatusInternalServerError)
			return
		}

		res := responseBody{Success: true}

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleRemoveCategory() http.HandlerFunc {
	type responseBody struct {
		Success bool `json:"success"`
	}

	return func(w http.ResponseWriter, r *http.Request) {
		clientID := r.Header.Get("client-id")
		category := r.PathValue("category")
		// TODO: error treatment
		if err := g.removeCategoryFromClient(clientID, category); err != nil {
			http.Error(w, "failed to remove category: "+err.Error(), http.StatusInternalServerError)
			return
		}

		res := responseBody{Success: true}

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleNotifications() http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		clientID := r.Header.Get("client-id")
		w.Header().Set("Content-Type", "text/event-stream")
		w.Header().Set("Cache-Control", "no-cache")
		w.Header().Set("Connection", "keep-alive")
		// Enable CORS if your frontend is on a different domain/port
		// w.Header().Set("Access-Control-Allow-Origin", "*")

		// 2. Ensure the response writer supports flushing
		flusher, ok := w.(http.Flusher)
		if !ok {
			http.Error(w, "Streaming unsupported!", http.StatusInternalServerError)
			return
		}

		log.Println("Client connected")

		client := newClient(clientID)
		g.broker.newClients <- client

		defer func() {
			g.broker.closingClients <- client.id
		}()

		ctx := r.Context()

		enc := json.NewEncoder(w)

		for {
			select {
			case <-ctx.Done():
				// Client disconnected or connection lost
				log.Println("Client disconnected")
				return
			case event := <-client.c:
				if err := enc.Encode(event); err != nil {
					slog.Error("error: " + err.Error())
				}
				flusher.Flush()
			}
		}
	}
}

func (g *gateway) handleVoteDeal() http.HandlerFunc {
	type requestBody struct {
		ID string `json:"id"`
		Up bool   `json:"up"`
	}
	type responseBody struct {
		Success bool `json:"success"`
	}

	return func(w http.ResponseWriter, r *http.Request) {
		reqBody, err := decode[requestBody](r)
		if err != nil {
			http.Error(w, "failed to decode req: "+err.Error(), http.StatusInternalServerError)
			return
		}

		promo, found := g.promocoes[reqBody.ID]
		if !found {
			http.Error(w, "failed to vote, not found", http.StatusNotFound)
			return
		}

		vote := ranking.Vote{Promocao: promo, Up: reqBody.Up}

		if err := g.votar(vote); err != nil {
			http.Error(w, "failed to vote: "+err.Error(), http.StatusInternalServerError)
			return
		}

		res := responseBody{Success: true}

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleAddDeal() http.HandlerFunc {
	type responseBody struct {
		Success bool `json:"success"`
	}

	return func(w http.ResponseWriter, r *http.Request) {
		signature := r.Header.Get("x-signature")

		bodyBytes, err := io.ReadAll(r.Body)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		defer r.Body.Close()

		err = g.cadastrar(bodyBytes, signature)
		if err != nil {
			http.Error(w, "failed to add deal: "+err.Error(), http.StatusInternalServerError)
			return
		}

		res := responseBody{Success: true}

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleListDeals() http.HandlerFunc {
	type responseBody struct {
		Success bool                `json:"success"`
		Deals   []promocao.Promocao `json:"deals"`
	}

	return func(w http.ResponseWriter, _ *http.Request) {
		deals := g.deals()
		if deals == nil {
			deals = []promocao.Promocao{}
		}
		res := responseBody{true, deals}

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func (g *gateway) handleGetHealth() http.HandlerFunc {
	type responseBody struct {
		Success bool   `json:"success"`
		Uptime  string `json:"uptime"`
	}

	res := responseBody{Success: true}

	up := time.Now()

	return func(w http.ResponseWriter, _ *http.Request) {
		res.Uptime = time.Since(up).String()

		if err := encode(w, nil, http.StatusOK, res); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
	}
}

func encode[T any](w http.ResponseWriter, _ *http.Request, status int, v T) error {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(v); err != nil {
		return fmt.Errorf("encode json: %w", err)
	}
	return nil
}

func decode[T any](r *http.Request) (T, error) {
	var v T
	if err := json.NewDecoder(r.Body).Decode(&v); err != nil {
		return v, fmt.Errorf("decode json: %w", err)
	}
	return v, nil
}
