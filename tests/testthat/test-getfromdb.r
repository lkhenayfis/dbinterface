
# arrow fica emitindo um aviso que não dá pra controlar diretamente. mesmo desligando pelas opcoes
# do pacote ele continua saindo
w <- options()$warn
options(warn = -1)

test_that("Correcao de POSIX", {

    oldtz <- Sys.getenv("TZ")
    Sys.setenv("TZ" = "GMC")

    dat <- data.table(seq.POSIXt(as.POSIXct("2020-01-01 00:00:00"), length.out = 30, by = "30 min"))
    corrig <- corrigeposix(dat)

    Sys.setenv("TZ" = oldtz)

    expect_equal(attr(corrig$V1, "tzone"), "GMT")
    expect_equal(as.character(corrig$V1), as.character(dat$V1))
})

test_that("Leitura de banco mock", {

    arq  <- system.file("extdata/cpart_parquet/schema.json", package = "dbinterface")
    conn <- conectamock(arq)

    dat1 <- getfromdb(conn, "subbacias", codigo = "AVERMELHA")
    expect_snapshot_value(unlist(dat1), style = "deparse")

    dat1 <- getfromdb(conn, "vazoes", data = "2020-01-01", codigo = "AVERMELHA")
    expect_snapshot_value(unlist(dat1), style = "deparse")
})

test_that("Leitura de banco S3 padrao", {
    skip_if_no_localstack()
    arq <- "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/schema.json"
    conn <- conectamock(arq)
    conn_local <- conectamock(system.file("extdata/cpart_parquet/schema.json", package = "dbinterface"))

    dat1 <- getfromdb(conn, "subbacias", codigo = "AVERMELHA")
    expect_identical(dat1, getfromdb(conn_local, "subbacias", codigo = "AVERMELHA"))

    dat2 <- getfromdb(conn, "precipitacao_observada", codigo = "AVERMELHA",
        data_previsao = "2020-01-01")
    dat2_local <- getfromdb(conn_local, "precipitacao_observada", codigo = "AVERMELHA",
        data_previsao = "2020-01-01")
    expect_identical(dat2, dat2_local)
})

test_that("conectamorgana e bloqueado enquanto a API esta offline", {
    arq <- "s3://ons-pem-historico/hidro/rodadas-smap/sintetico/schema.json"
    expect_error(conectamorgana(arq), "morgana atualmente indisponivel")
})

options(warn = w)
