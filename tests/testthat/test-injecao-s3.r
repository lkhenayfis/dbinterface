
uri_schema_s3 <- "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/schema.json"
uri_tabela_s3 <- "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/./ass"
chave_listada <- "hidro/rodadas-smap/sintetico/./ass/schema.json"

isola_config_s3 <- function(env = parent.frame()) {
    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ), .local_envir = env)
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA), .local_envir = env)
}

configura_endpoint_s3 <- function(env = parent.frame()) {
    withr::local_options(list(
        dbinterface.s3.endpoint = "127.0.0.1:4566",
        dbinterface.s3.region = "",
        dbinterface.s3.use_https = FALSE
    ), .local_envir = env)
}

grava_chamadas_aws_s3 <- function(env = parent.frame()) {
    rec <- new.env()
    local_mocked_bindings(
        s3read_using = function(FUN, ..., object, bucket, opts = NULL, filename = NULL) {
            rec$leitura <- list(object = object, bucket = bucket, opts = opts)
            invisible(NULL)
        },
        s3write_using = function(x, FUN, ..., object, bucket, opts = NULL) {
            rec$escrita <- list(object = object, bucket = bucket, opts = opts)
            invisible(NULL)
        },
        get_bucket = function(...) {
            rec$listagem <- list(...)
            list(list(Key = chave_listada))
        },
        .package = "aws.s3",
        .env = env
    )
    rec
}

opts_configuradas <- list(base_url = "127.0.0.1:4566", region = "", use_https = FALSE)

test_that("Leitura s3 nao configurada repassa opts = list()", {

    skip_if_not_installed("aws.s3")
    isola_config_s3()
    rec <- grava_chamadas_aws_s3()

    outer_reader_s3(inner_reader_json)(uri_schema_s3)

    expect_identical(rec$leitura$opts, list())
    expect_equal(rec$leitura$bucket, "s3://ons-pem-historico/")
    expect_equal(rec$leitura$object, "hidro/rodadas-smap/sintetico/schema.json")
})

test_that("Escrita s3 nao configurada repassa opts = list()", {

    skip_if_not_installed("aws.s3")
    isola_config_s3()
    rec <- grava_chamadas_aws_s3()

    outer_writer_s3(inner_writer_json)(list(a = 1), uri_schema_s3)

    expect_identical(rec$escrita$opts, list())
    expect_equal(rec$escrita$bucket, "s3://ons-pem-historico/")
    expect_equal(rec$escrita$object, "hidro/rodadas-smap/sintetico/schema.json")
})

test_that("Listagem s3 nao configurada chama get_bucket com dois argumentos posicionais", {

    skip_if_not_installed("aws.s3")
    isola_config_s3()
    rec <- grava_chamadas_aws_s3()
    tab <- structure(list(), uri = uri_tabela_s3, class = c("tabela_s3", "tabela"))

    out <- lista_conteudo(tab)

    expect_identical(
        rec$listagem,
        list("s3://ons-pem-historico/", "hidro/rodadas-smap/sintetico/./ass/")
    )
    expect_equal(out, "schema.json")
})

test_that("Leitura, escrita e listagem s3 configuradas repassam endpoint, region e use_https", {

    skip_if_not_installed("aws.s3")
    isola_config_s3()
    configura_endpoint_s3()
    rec <- grava_chamadas_aws_s3()
    tab <- structure(list(), uri = uri_tabela_s3, class = c("tabela_s3", "tabela"))

    outer_reader_s3(inner_reader_json)(uri_schema_s3)
    outer_writer_s3(inner_writer_json)(list(a = 1), uri_schema_s3)
    lista_conteudo(tab)

    expect_identical(rec$leitura$opts, opts_configuradas)
    expect_identical(rec$escrita$opts, opts_configuradas)
    expect_identical(
        rec$listagem,
        c(list("s3://ons-pem-historico/", "hidro/rodadas-smap/sintetico/./ass/"), opts_configuradas)
    )
})

test_that("Opcoes s3 sao avaliadas na chamada e nao na construcao do leitor", {

    skip_if_not_installed("aws.s3")
    isola_config_s3()
    rec <- grava_chamadas_aws_s3()
    leitor <- outer_reader_s3(inner_reader_json)

    configura_endpoint_s3()
    leitor(uri_schema_s3)

    expect_identical(rec$leitura$opts, opts_configuradas)
})
