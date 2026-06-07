// Package notificacao
package notificacao

import (
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"log/slog"
	"net/smtp"

	"github.com/rabbitmq/amqp091-go"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/promocao"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/rabbitmq"
)

type notificacao struct {
	rq         *rabbitmq.RabbitMQ
	smtpClient *smtp.Client
	stores     map[string]Store
}

type Store struct {
	ID    string `json:"id"`
	Email string `json:"email"`
}

func NewNotificacao(rabbitMqURL, smtpHost string) (*notificacao, error) {
	rq, err := rabbitmq.NewRabbitMQ(rabbitMqURL)
	if err != nil {
		return nil, fmt.Errorf("failed to connect to rabbitmq: %w", err)
	}

	if err := rq.DeclareExchangePromocoes(); err != nil {
		return nil, err
	}

	c, err := smtp.Dial(smtpHost)
	if err != nil {
		return nil, err
	}

	return &notificacao{
		rq:         rq,
		smtpClient: c,
		stores:     map[string]Store{},
	}, nil
}

func (n *notificacao) Run() error {
	defer func() {
		// Send the QUIT command and close the connection.
		if err := n.smtpClient.Quit(); err != nil {
			log.Fatal(err)
		}
	}()

	promoQueue, err := n.rq.Channel().QueueDeclare("", true, false, true, false, nil)
	if err != nil {
		return errors.New("failed to declare queue: " + err.Error())
	}

	if err := n.rq.Channel().QueueBind(promoQueue.Name, "promocao.publicada", "promocoes", false, nil); err != nil {
		return errors.New("failed to bind promocoes_verificadas queue to promocoes exchange: " + err.Error())
	}

	if err := n.rq.Channel().QueueBind(promoQueue.Name, "promocao.destaque", "promocoes", false, nil); err != nil {
		return errors.New("failed to bind promocoes_destaque queue to promocoes exchange: " + err.Error())
	}

	promoc, err := n.rq.Channel().Consume(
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

	registerStoresQueue, err := n.rq.Channel().QueueDeclare("", true, false, true, false, nil)
	if err != nil {
		return errors.New("failed to declare queue: " + err.Error())
	}
	if err := n.rq.Channel().QueueBind(registerStoresQueue.Name, "store.config", "promocoes", false, nil); err != nil {
		return errors.New("failed to bind queue to promocoes exchange: " + err.Error())
	}

	registerStoresc, err := n.rq.Channel().Consume(
		registerStoresQueue.Name,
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

	go n.notifyPromoCategory(promoc)
	go n.watchRegisterStores(registerStoresc)

	// keep running indefinitely
	select {}
}

func (n *notificacao) notifyPromoCategory(promosChan <-chan amqp091.Delivery) {
	for msg := range promosChan {
		go func(msg amqp091.Delivery) {
			var promo promocao.Promocao
			if err := json.Unmarshal(msg.Body, &promo); err != nil {
				slog.Error("failed to unmarshal json: " + err.Error())
				return
			}

			if promo.Destaque {
				n.notifyHotDealsToStores(promo)
			}
			if err := n.rq.Channel().Publish("promocoes", "promocao.categoria."+promo.Categoria, false, false, amqp091.Publishing{
				ContentType: "application/json",
				Body:        msg.Body,
			}); err != nil {
				slog.Error("failed to publish message to exchange: " + err.Error())
			}
		}(msg)
	}
}

func (n *notificacao) watchRegisterStores(registerStoresc <-chan amqp091.Delivery) {
	for msg := range registerStoresc {
		go func(msg amqp091.Delivery) {
			var s Store
			if err := json.Unmarshal(msg.Body, &s); err != nil {
				slog.Error("failed to unmarshal json: " + err.Error())
				return
			}

			n.stores[s.ID] = s
		}(msg)
	}
}

func (n *notificacao) sendMail(to, subject, content string) {
	if err := n.smtpClient.Mail("sender@example.org"); err != nil {
		log.Fatal(err)
	}
	if err := n.smtpClient.Rcpt(to); err != nil {
		log.Fatal(err)
	}

	subj := "Subject: " + subject + "\r\n"
	contentType := "Content-Type: text/plain; charset=UTF-8\r\n"
	toHeader := "To: " + to + "\r\n"
	body := content + "\r\n"
	message := subj + toHeader + contentType + "\r\n" + body

	// Send the email body.
	wc, err := n.smtpClient.Data()
	if err != nil {
		log.Fatal(err)
	}
	_, err = fmt.Fprint(wc, message)
	if err != nil {
		log.Fatal(err)
	}
	err = wc.Close()
	if err != nil {
		log.Fatal(err)
	}
}

func (n *notificacao) notifyHotDealsToStores(promo promocao.Promocao) {
	if !promo.Destaque {
		return
	}
	for _, s := range n.stores {
		n.sendMail(s.Email, "Hot deal: "+promo.Titulo, "New hot deal, check it out: "+promo.Titulo+" ("+promo.Categoria+")")
	}
}
