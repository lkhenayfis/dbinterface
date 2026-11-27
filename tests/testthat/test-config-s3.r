
test_that("Testa s3_endpoint_opts -- sem configuracao retorna lista vazia", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))

    expect_identical(s3_endpoint_opts(), list())
})

test_that("Testa s3_endpoint_opts -- endpoint vindo de opcao", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))

    withr::local_options(list(dbinterface.s3.endpoint = "127.0.0.1:4566"))

    expect_identical(s3_endpoint_opts(), list(base_url = "127.0.0.1:4566"))
})

test_that("Testa s3_endpoint_opts -- endpoint vindo de variavel de ambiente", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = "env-host:1111"))

    expect_identical(s3_endpoint_opts(), list(base_url = "env-host:1111"))

    withr::local_options(list(dbinterface.s3.endpoint = "opt-host:2222"))

    expect_identical(s3_endpoint_opts(), list(base_url = "opt-host:2222"))
})

test_that("Testa s3_endpoint_opts -- region vazia e mantida e region ausente nao aparece", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))

    expect_false("region" %in% names(s3_endpoint_opts()))

    withr::local_options(list(dbinterface.s3.region = ""))

    expect_true("region" %in% names(s3_endpoint_opts()))
    expect_identical(s3_endpoint_opts()$region, "")
})

test_that("Testa use_s3_endpoint -- use_https e coagido com isTRUE", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))

    use_s3_endpoint(use_https = "yes")
    expect_identical(getOption("dbinterface.s3.use_https"), FALSE)
    expect_identical(s3_endpoint_opts(), list(use_https = FALSE))

    use_s3_endpoint(use_https = TRUE)
    expect_identical(getOption("dbinterface.s3.use_https"), TRUE)
    expect_identical(s3_endpoint_opts(), list(use_https = TRUE))
})

test_that("Testa use_s3_endpoint -- NULL preserva opcoes, retorno invisivel e chamada completa", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))

    use_s3_endpoint(endpoint = "127.0.0.1:4566")
    use_s3_endpoint(region = "")
    use_s3_endpoint()
    expect_identical(getOption("dbinterface.s3.endpoint"), "127.0.0.1:4566")
    expect_identical(getOption("dbinterface.s3.region"), "")
    expect_null(getOption("dbinterface.s3.use_https"))

    res <- expect_invisible(use_s3_endpoint(use_https = FALSE))
    expect_identical(res, s3_endpoint_opts())

    expect_identical(
        use_s3_endpoint(endpoint = "127.0.0.1:4566", region = "", use_https = FALSE),
        list(base_url = "127.0.0.1:4566", region = "", use_https = FALSE)
    )
})

test_that("Testa s3_endpoint_opts -- nao ha fallback para AWS_DEFAULT_REGION", {

    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_DEFAULT_REGION = "us-east-1", AWS_S3_ENDPOINT = NA))

    expect_identical(s3_endpoint_opts(), list())
})

test_that("Testa split_uri_s3 -- identico ao split legado para URIs sem segmento ponto", {

    legacy <- function(u, dir) {
        x <- strsplit(u, "/")[[1]]
        bucket <- do.call(file.path, as.list(c(head(x, 3), "")))
        segs <- x[-seq(3)]
        if (dir) segs <- c(segs, "")
        key <- do.call(file.path, as.list(segs))
        return(list(bucket = bucket, key = key))
    }

    uris <- c(
        "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/schema.json",
        "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/",
        "s3://b/k",
        "s3://b/k1/../k2",
        "s3://b/k1//k2",
        "s3://b/.k/a.b"
    )

    invisible(lapply(c(FALSE, TRUE), function(dir) {
        lapply(uris, function(u) {
            expect_identical(split_uri_s3(u, dir), legacy(u, dir), info = paste(u, dir))
        })
    }))
})

test_that("BUG FIX: split_uri_s3 descarta segmentos '.' da chave", {

    expect_identical(
        split_uri_s3("s3://b/k1/./k2", dir = TRUE),
        list(bucket = "s3://b/", key = "k1/k2/")
    )
    expect_identical(
        split_uri_s3("s3://ons-pem-historico/hidro/rodadas-smap/sintetico/./ass", dir = TRUE),
        list(bucket = "s3://ons-pem-historico/", key = "hidro/rodadas-smap/sintetico/ass/")
    )
    expect_identical(
        split_uri_s3("s3://ons-pem-historico/hidro/rodadas-smap/sintetico/./ass/schema.json"),
        list(
            bucket = "s3://ons-pem-historico/",
            key = "hidro/rodadas-smap/sintetico/ass/schema.json"
        )
    )
    expect_identical(
        split_uri_s3("s3://ons-pem-historico/hidro/rodadas-smap/modelos/./modelos", dir = TRUE)$key,
        "hidro/rodadas-smap/modelos/modelos/"
    )
})
