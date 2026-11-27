# LocalStack para os testes de S3

Mock de S3 local, sem TLS, sem DNS publico e sem token de autenticacao, usado pelos testes de S3 do
pacote. Serve em `http://127.0.0.1:4566` (apenas loopback, estilo path, qualquer credencial
nao-vazia e aceita, regiao ignorada).

## Uso

Na raiz do repositorio:

```sh
docker compose -f dev/localstack/docker-compose.yml up -d --wait
Rscript -e 'devtools::test()'
docker compose -f dev/localstack/docker-compose.yml down
```

`--wait` garante que o bucket esta semeado: o container so fica `healthy` depois que
`init/ready.d/seed.sh` termina com sucesso. Se o seed falhar, `up --wait` retorna com erro em cerca de
150 s; use `docker compose -f dev/localstack/docker-compose.yml logs localstack` para diagnosticar.

O estado e efemero: cada `up` recria o bucket `ons-pem-historico` a partir de `inst/extdata`
(montado somente leitura em `/fixtures`).

Com o container parado, os testes de S3 sao pulados. Para transformar o skip em falha, defina
`DBINTERFACE_REQUIRE_LOCALSTACK=true` (usado no CI).

## Imagem

A imagem esta fixada em `localstack/localstack:4.14.0`, a ultima tag da comunidade que roda sem
`LOCALSTACK_AUTH_TOKEN`; desde 2026-03-23 as imagens atuais exigem o token. A escolha mantem os
testes offline e o CI sem segredos, ao custo de nao receber correcoes de seguranca nem atualizacoes
de paridade com a AWS. Nao atualize a tag sem reavaliar essa decisao.

## Credenciais

As credenciais `test`/`test` sao ficticias: o LocalStack aceita qualquer valor nao-vazio. Nao
coloque credenciais reais neste diretorio.
