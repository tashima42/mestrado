// Package ranking recebe e computa votos
package ranking

import (
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"sync"

	"github.com/rabbitmq/amqp091-go"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/promocao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/rabbitmq"
)

const hotDealThreshold = 5

type ranking struct {
	rq         *rabbitmq.RabbitMQ
	promoVotes map[string]*PromoVotes
	mu         *sync.Mutex
}

type Vote struct {
	Promocao promocao.Promocao `json:"promocao"`
	Up       bool              `json:"up"`
}

type PromoVotes struct {
	Promocao promocao.Promocao
	Votes    int
}

func NewRanking(rabbitMqURL string) (*ranking, error) {
	rq, err := rabbitmq.NewRabbitMQ(rabbitMqURL)
	if err != nil {
		return nil, fmt.Errorf("failed to connect to rabbitmq: %w", err)
	}

	if err := rq.DeclareExchangePromocoes(); err != nil {
		return nil, err
	}

	return &ranking{
		rq:         rq,
		promoVotes: map[string]*PromoVotes{},
		mu:         &sync.Mutex{},
	}, nil
}

func (r *ranking) Run() error {
	votosQueue, err := r.rq.Channel().QueueDeclare("", true, false, true, false, nil)
	if err != nil {
		return errors.New("failed to declare queue: " + err.Error())
	}

	if err := r.rq.Channel().QueueBind(votosQueue.Name, "promocao.voto", "promocoes", false, nil); err != nil {
		return errors.New("failed to bind queue to promocoes exchange: " + err.Error())
	}

	votosChan, err := r.rq.Channel().Consume(
		votosQueue.Name,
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

	for msg := range votosChan {
		go func(msg amqp091.Delivery) {
			var vote Vote
			if err := json.Unmarshal(msg.Body, &vote); err != nil {
				slog.Error("failed to unmarshal json: " + err.Error())
				return
			}

			slog.Info(fmt.Sprintf("Voto: %+v\n", vote))

			r.mu.Lock()
			defer r.mu.Unlock()

			if _, found := r.promoVotes[vote.Promocao.ID]; !found {
				r.promoVotes[vote.Promocao.ID] = &PromoVotes{vote.Promocao, 0}
			}

			if vote.Up {
				r.promoVotes[vote.Promocao.ID].Votes += 1
			} else {
				r.promoVotes[vote.Promocao.ID].Votes -= 1
				// don't calc hot deals on down votes
				return
			}

			if err := r.calcHotDeals(vote.Promocao.ID); err != nil {
				slog.Error("failed to calc hot deal: " + err.Error())
				return
			}
		}(msg)
	}

	return nil
}

func (r *ranking) calcHotDeals(id string) error {
	pv, found := r.promoVotes[id]
	if !found {
		return errors.New("promo vote not found: " + id)
	}

	if pv.Votes < hotDealThreshold {
		return nil
	}

	pv.Promocao.Destaque = true
	promoBody, err := json.Marshal(pv.Promocao)
	if err != nil {
		return fmt.Errorf("failed to marshal promo to json: %w", err)
	}

	if err := r.rq.Channel().Publish("promocoes", "promocao.destaque", false, false, amqp091.Publishing{
		ContentType: "application/json",
		Body:        promoBody,
	}); err != nil {
		return fmt.Errorf("failed to publish message to exchange: %w", err)
	}

	slog.Info("Hot deal published: " + pv.Promocao.ID)

	return nil
}
