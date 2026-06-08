# Promocoes

## RabbitMQ

```sh
docker run \
  -d \
  -p 5672:5672 \
  --env RABBITMQ_DEFAULT_USER=user \
  --env RABBITMQ_DEFAULT_PASS=password \
  --name rabbit \
  rabbitmq:4.2
```

## Mailpit

```sh
docker run -d \
  --restart unless-stopped \
  --name=mailpit \
  -p 8025:8025 \
  -p 1025:1025 \
  axllent/mailpit
```

## Build

```sh
make
```

## Create keys

```sh
./dist/promocoes crypto -n promocao -p promocao
cp ./promocao/promocao.key front/priv/keys/store.key
```

## Run services

Run each one in a separate terminal

```sh
./dist/promocoes gateway
./dist/promocoes ranking
./dist/promocoes promocao
./dist/promocoes notificacao
cd front
mix phx.server
```
