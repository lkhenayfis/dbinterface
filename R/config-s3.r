################################### CONFIGURACAO DE ENDPOINT S3 ####################################

#' Configura Endpoint S3 Para A Sessao
#'
#' Define, para a sessao corrente, o endpoint S3 usado pelas operacoes de leitura, escrita e
#' listagem de `dbinterface` em buckets S3. Argumentos `NULL` deixam inalterada a opcao
#' correspondente, de modo que a funcao pode ser chamada varias vezes para compor a configuracao.
#'
#' Os valores sao guardados nas opcoes `dbinterface.s3.endpoint`, `dbinterface.s3.region` e
#' `dbinterface.s3.use_https`. Sem nenhuma configuracao, `dbinterface` mantem o comportamento
#' padrao do `aws.s3` contra a AWS. A lista efetivamente repassada ao `aws.s3` pode ser consultada
#' com [s3_endpoint_opts()].
#'
#' **Confianca no endpoint.** O endpoint configurado recebe requisicoes assinadas com SigV4 que
#' carregam o ID da chave de acesso (e, em hosts AWS, o token de sessao). Com `use_https = FALSE`
#' estes cabecalhos e os corpos dos objetos trafegam em texto claro, o que so e adequado para
#' mocks em loopback, como o LocalStack em `127.0.0.1`. Alem disso, objetos `rds` sao
#' desserializados com `readRDS`, portanto o endpoint precisa ser confiavel. Nenhuma validacao do
#' endpoint e feita pelo pacote.
#'
#' @param endpoint `character(1)` no formato `host[:porta]`, por exemplo `"127.0.0.1:4566"`.
#'     `NULL` nao altera a opcao. Na ausencia da opcao, e lida a variavel de ambiente
#'     `AWS_S3_ENDPOINT`.
#' @param region `character(1)` com a regiao. Use `""` para endpoints custom, o que evita o prefixo
#'     `<regiao>.<host>` do `aws.s3`. `NULL` nao altera a opcao.
#' @param use_https logico, coagido com `isTRUE()`: qualquer valor diferente de `TRUE` armazena
#'     `FALSE`. Use `FALSE` para mocks em HTTP local. `NULL` nao altera a opcao.
#'
#' @return Invisivelmente, a lista de opcoes retornada por [s3_endpoint_opts()].
#'
#' @examples
#' old <- options(
#'     dbinterface.s3.endpoint = NULL,
#'     dbinterface.s3.region = NULL,
#'     dbinterface.s3.use_https = NULL
#' )
#' use_s3_endpoint(endpoint = "127.0.0.1:4566", region = "", use_https = FALSE)
#' options(old)
#'
#' @export
use_s3_endpoint <- function(endpoint = NULL, region = NULL, use_https = NULL) {
    if (!is.null(endpoint)) options(dbinterface.s3.endpoint = endpoint)
    if (!is.null(region)) options(dbinterface.s3.region = region)
    if (!is.null(use_https)) options(dbinterface.s3.use_https = isTRUE(use_https))
    invisible(s3_endpoint_opts())
}

#' Opcoes De Transporte S3 Para aws.s3
#'
#' Monta a lista passada como `opts =` para `s3read_using()` e `s3write_using()` e, via
#' `do.call()`, como `...` para `get_bucket()`. Retorna `list()` quando nada esta configurado.
#'
#' Os elementos sao lidos a cada chamada das opcoes `dbinterface.s3.endpoint` (com a variavel de
#' ambiente `AWS_S3_ENDPOINT` como alternativa), `dbinterface.s3.region` e
#' `dbinterface.s3.use_https`. Apenas o endpoint possui alternativa por variavel de ambiente:
#' `region` e `use_https` vem somente das opcoes e, quando nao definidos, ficam ausentes da lista.
#' Em particular, `region = ""` esta presente na lista. Veja [use_s3_endpoint()] para a
#' configuracao e para as consideracoes de confianca no endpoint.
#'
#' @return Lista nomeada, possivelmente vazia, cujos nomes sao um subconjunto ordenado de
#'     `base_url`, `region` e `use_https`.
#'
#' @examples
#' s3_endpoint_opts()
#'
#' @export
s3_endpoint_opts <- function() {
    endpoint <- getOption("dbinterface.s3.endpoint", Sys.getenv("AWS_S3_ENDPOINT", ""))
    region <- getOption("dbinterface.s3.region", NA_character_)
    use_https <- getOption("dbinterface.s3.use_https", NA)

    opts <- list()
    if (nzchar(endpoint)) opts$base_url <- endpoint
    if (!is.na(region)) opts$region <- region
    if (!is.na(use_https)) opts$use_https <- isTRUE(use_https)
    return(opts)
}

# AUXILIARES ---------------------------------------------------------------------------------------

split_uri_s3 <- function(uri, dir = FALSE) {
    parts <- strsplit(uri, "/")[[1]]
    bucket <- do.call(file.path, as.list(c(head(parts, 3), "")))
    segs <- parts[-seq(3)]
    segs <- segs[segs != "."]
    if (dir) segs <- c(segs, "")
    key <- do.call(file.path, as.list(segs))
    return(list(bucket = bucket, key = key))
}
