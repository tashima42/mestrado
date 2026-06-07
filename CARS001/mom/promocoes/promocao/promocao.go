// Package promocao encapsulates logic behind voting and publishing deals
package promocao

import (
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"log"
	"log/slog"

	"github.com/google/uuid"
	"github.com/rabbitmq/amqp091-go"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/crypto"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/rabbitmq"
)

type Promocao struct {
	ID        string `json:"id"`
	Titulo    string `json:"titulo"`
	Categoria string `json:"categoria"`
	Destaque  bool   `json:"destaque"`
}

func NewPromocao(titulo, categoria string) Promocao {
	return Promocao{ID: uuid.New().String(), Titulo: titulo, Categoria: categoria}
}

type verificador struct {
	rq        *rabbitmq.RabbitMQ
	publicKey *rsa.PublicKey
}

func NewVerificador(rabbitMqURL, promocaoPublicKeyPath string) (*verificador, error) {
	publicKey, err := crypto.ParsePublicKey(promocaoPublicKeyPath)
	if err != nil {
		return nil, fmt.Errorf("failed to parse promocao private key: %w", err)
	}
	rq, err := rabbitmq.NewRabbitMQ(rabbitMqURL)
	if err != nil {
		return nil, fmt.Errorf("failed to connect to rabbitmq: %w", err)
	}

	if err := rq.DeclareExchangePromocoes(); err != nil {
		return nil, err
	}

	return &verificador{
		rq:        rq,
		publicKey: publicKey,
	}, nil
}

func (v *verificador) Run() error {
	q, err := v.rq.Channel().QueueDeclare(
		"",
		true,
		false,
		true,
		false,
		nil,
	)
	if err != nil {
		return fmt.Errorf("failed to declare queue: %w", err)
	}

	// Esse serviço recebe eventos indicando que novas promoções foram recebidas.
	if err := v.rq.Channel().QueueBind(q.Name, "promocao.recebida", "promocoes", false, nil); err != nil {
		return fmt.Errorf("failed to bind fila_promocao queue to promocoes exchange: %w", err)
	}

	msgs, err := v.rq.Channel().Consume(
		q.Name,
		"",
		false,
		false,
		false,
		false,
		nil,
	)
	if err != nil {
		return fmt.Errorf("failed to register consumer: %w", err)
	}

	// Ao receber um evento, o serviço deve inicialmente validar a assinatura digital da mensagem para garantir sua
	// autenticidade e integridade. Quando um evento de promoção é validado, o serviço registra
	// a promoção, assina e publica um novo evento informando que a promoção foi
	// disponibilizada no sistema.
	// O microsserviço Promocao consome os eventos promocao.recebida, assina digitalmente e publica eventos promocao.publicada.
	for msg := range msgs {
		go func(msg amqp091.Delivery) {
			signature, found := msg.Headers["x-signature"]
			if !found {
				slog.Error("signature header not found")
				return
			}
			s, ok := signature.(string)
			if !ok {
				slog.Error("failed to transform signature to bytes")
				return
			}

			slog.Info(string(msg.Body))
			slog.Info(s)

			sigb, err := base64.StdEncoding.DecodeString(s)
			if err != nil {
				log.Fatal(err)
			}

			if err := crypto.Verify(v.publicKey, msg.Body, sigb); err != nil {
				slog.Error("failed to verify message: " + err.Error())
				return
			}
			slog.Info("assinatura validada")
			var promocao Promocao

			if err := json.Unmarshal(msg.Body, &promocao); err != nil {
				slog.Error("failed to unmarshal json: " + err.Error())
				return
			}

			promocao.ID = uuid.New().String()

			promoBody, err := json.Marshal(promocao)
			if err != nil {
				slog.Error("failed to marshal json: " + err.Error())
				return
			}

			slog.Info(fmt.Sprintf("Promocao: %+v\n", promocao))

			if err := v.rq.Channel().Publish("promocoes", "promocao.publicada", false, false, amqp091.Publishing{
				ContentType: "application/json",
				Body:        promoBody,
			}); err != nil {
				slog.Error("failed to publish message to exchange: " + err.Error())
				return
			}

			if err := msg.Ack(false); err != nil {
				slog.Error("failed to ack message: " + err.Error())
				return
			}
		}(msg)
	}
	return nil
}
