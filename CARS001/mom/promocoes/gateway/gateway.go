// Package gateway
package gateway

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/rabbitmq/amqp091-go"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/notificacao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/promocao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/rabbitmq"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/ranking"
)

const (
	heartbeatEvent     = "heartbeat"
	verifiedPromoEvent = "verified-promo"
)

type gateway struct {
	rq         *rabbitmq.RabbitMQ
	broker     *broker
	mu         *sync.Mutex
	promocoes  map[string]promocao.Promocao
	httpServer *http.Server
}

type event struct {
	ID       string             `json:"id"`
	Promocao *promocao.Promocao `json:"promocao,omitempty"`
	Event    string             `json:"event"`
}

type client struct {
	id         string
	categories map[string]bool
	c          chan event
}

type broker struct {
	clients        map[string]*client
	newClients     chan *client
	closingClients chan string
	events         chan event
	mu             sync.RWMutex
}

func newBroker() *broker {
	return &broker{
		clients:        make(map[string]*client),
		newClients:     make(chan *client),
		closingClients: make(chan string),
		events:         make(chan event),
	}
}

func newClient(id string) *client {
	return &client{
		id:         id,
		categories: make(map[string]bool),
		c:          make(chan event, 10),
	}
}

func (b *broker) run() {
	go b.heartbeats()

	for {
		select {
		case client := <-b.newClients:
			b.mu.Lock()
			b.clients[client.id] = client
			b.mu.Unlock()
		case clientID := <-b.closingClients:
			b.mu.Lock()
			client, found := b.clients[clientID]
			if !found {
				continue
			}
			close(client.c)
			delete(b.clients, clientID)
			b.mu.Unlock()
		case event := <-b.events:
			b.mu.RLock()
			for _, client := range b.clients {
				isHeartbeat := event.Event == heartbeatEvent
				hasCategory := false
				if event.Promocao != nil {
					_, hasCategory = client.categories[event.Promocao.Categoria]
				}
				if !isHeartbeat && !hasCategory {
					slog.Info("client not subscribed to category, skipping", slog.String("category", event.Promocao.Categoria))
					continue
				}
				select {
				case client.c <- event:
					slog.Info("sent event to client")
				default:
				}
			}
			b.mu.RUnlock()
		}
	}
}

func (b *broker) broadcast(ev event) {
	b.events <- ev
}

func (b *broker) heartbeats() {
	ticker := time.NewTicker(30 * time.Second)
	defer ticker.Stop()

	for range ticker.C {
		b.broadcast(event{ID: "0", Promocao: nil, Event: heartbeatEvent})
	}
}

func NewGateway(rabbitMqURL string, httpPort int) (*gateway, error) {
	rq, err := rabbitmq.NewRabbitMQ(rabbitMqURL)
	if err != nil {
		return nil, fmt.Errorf("failed to connect to rabbitmq: %w", err)
	}

	if err := rq.DeclareExchangePromocoes(); err != nil {
		return nil, err
	}

	g := gateway{
		rq:        rq,
		mu:        &sync.Mutex{},
		promocoes: map[string]promocao.Promocao{},
		broker:    newBroker(),
	}

	g.httpServer = g.newHTTPServer(httpPort)

	return &g, nil
}

func (g *gateway) Run() error {
	errChan := make(chan error, 1)

	ctx := context.Background()

	go func() {
		if err := g.httpServer.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			slog.Error("error: " + err.Error())
		}
	}()

	go g.broker.run()

	promoQueue, err := g.rq.Channel().QueueDeclare("", true, false, true, false, nil)
	if err != nil {
		return errors.New("failed to declare queue: " + err.Error())
	}

	// Esse serviço consome os eventos promocao.publicada e mantém uma lista local de promoções validadas, permitindo que os usuários listem apenas promoções já aprovadas pelo microsserviço Promocao.
	// if err := g.rq.Channel().QueueBind(promoQueue.Name, "promocao.publicada", "promocoes", false, nil); err != nil {
	// 	return errors.New("failed to bind queue to promocoes exchange: " + err.Error())
	// }
	// if err := g.rq.Channel().QueueBind(promoQueue.Name, "promocao.destaque", "promocoes", false, nil); err != nil {
	// 	return errors.New("failed to bind queue to promocoes exchange: " + err.Error())
	// }
	if err := g.rq.Channel().QueueBind(promoQueue.Name, "promocao.categoria.*", "promocoes", false, nil); err != nil {
		return errors.New("failed to bind queue to promocoes exchange: " + err.Error())
	}

	promoc, err := g.rq.Channel().Consume(
		promoQueue.Name,
		"",
		false,
		false,
		false,
		false,
		nil,
	)
	if err != nil {
		return errors.New("failed to register consumer: " + err.Error())
	}

	go g.listenForPromos(promoc)

	select {
	case err := <-errChan:
		return err
	case <-ctx.Done():
		slog.InfoContext(ctx, "shutting down server")

		// Shutdown the HTTP server first
		if err := g.httpServer.Shutdown(ctx); err != nil {
			return fmt.Errorf("server shutdown: %w", err)
		}
		return nil
	}
}

func (g *gateway) registerStore(s notificacao.Store) error {
	sb, err := json.Marshal(s)
	if err != nil {
		return err
	}
	return g.rq.Channel().Publish("promocoes", "store.config", false, false, amqp091.Publishing{
		ContentType: "application/json",
		Body:        sb,
	})
}

func (g *gateway) deals() []promocao.Promocao {
	var promocoes []promocao.Promocao
	g.mu.Lock()
	for _, promo := range g.promocoes {
		promocoes = append(promocoes, promo)
	}
	g.mu.Unlock()
	return promocoes
}

func (g *gateway) listenForPromos(promoc <-chan amqp091.Delivery) {
	for msg := range promoc {
		go func(msg amqp091.Delivery) {
			var promocao promocao.Promocao
			slog.Info("unmarshalling promo", slog.String("promo", string(msg.Body)))
			if err := json.Unmarshal(msg.Body, &promocao); err != nil {
				slog.Error("failed to unmarshal json: " + err.Error())
				return
			}

			g.mu.Lock()
			defer g.mu.Unlock()

			g.broker.broadcast(event{ID: uuid.New().String(), Promocao: &promocao, Event: verifiedPromoEvent})
			g.promocoes[promocao.ID] = promocao
		}(msg)
	}
}

func (g *gateway) cadastrar(body []byte, signature string) error {
	// O gateway publica eventos promocao.recebida, promocao.voto.
	if err := g.rq.Channel().Publish("promocoes", "promocao.recebida", false, false, amqp091.Publishing{
		ContentType: "application/json",
		Body:        body,
		Headers:     amqp091.Table{"x-signature": signature},
	}); err != nil {
		return fmt.Errorf("failed to publish message to exchange: %w", err)
	}

	return nil
}

func (g *gateway) votar(vote ranking.Vote) error {
	voteBody, err := json.Marshal(vote)
	if err != nil {
		return fmt.Errorf("failed to marshal vote to json: %w", err)
	}

	// O gateway publica eventos promocao.recebida, promocao.voto.
	if err := g.rq.Channel().Publish("promocoes", "promocao.voto", false, false, amqp091.Publishing{
		ContentType: "application/json",
		Body:        voteBody,
	}); err != nil {
		return fmt.Errorf("failed to publish message to exchange: %w", err)
	}
	return nil
}

func (g *gateway) addCategoryToClient(id, category string) error {
	g.broker.mu.Lock()
	defer g.broker.mu.Unlock()
	client, found := g.broker.clients[id]
	if !found {
		return errors.New("client not found")
	}
	client.categories[category] = true
	return nil
}

func (g *gateway) removeCategoryFromClient(id, category string) error {
	g.broker.mu.Lock()
	defer g.broker.mu.Unlock()
	client, found := g.broker.clients[id]
	if !found {
		return errors.New("client not found")
	}
	delete(client.categories, category)
	return nil
}
