test_that("Criacao de objetos 'campo'", {

    campo1 <- new_campo("int_teste", "int")
    expect_equal(campo1$nome, "int_teste")
    expect_equal(class(campo1), c("campo_int", "campo"))

    campo2 <- new_campo("float_teste", "float")
    expect_equal(campo2$nome, "float_teste")
    expect_equal(class(campo2), c("campo_float", "campo"))

    expect_error(campo_erro <- new_campo("teste_erro", "tipo_qualquer"))
})

test_that("Criacao de tabelas -- manual", {

    tabela1 <- new_tabela(
        "tabela_teste",
        list(
            new_campo("codigo", "string"),
            new_campo("data", "date"),
            new_campo("valor", "float")
        ),
        "/qualquer/caminho/local/",
        ".csv"
    )

    expect_equal(class(tabela1), c("tabela_local", "tabela"))
    expect_equal(attr(tabela1, "uri"), "/qualquer/caminho/local/")
    expect_equal(attr(tabela1, "tipo_arquivo"), ".csv")
    expect_true(is.null(attr(tabela1, "descricao")))
    expect_equal(attr(tabela1, "reader_func"), inner_reader_csv)
    expect_equal(attr(tabela1, "master"), data.table::data.table(tabela = "tabela_teste"))

    # print de tabela

    output <- capture.output(print(tabela1))
    expect_snapshot_value(output, style = "deparse")

    # forcando erros de omissao de args obrigatorios

    expect_error(new_tabela("teste", uri = "teste", tipo = "teste"))
    expect_error(new_tabela("teste", uri = "teste", campos = "teste"))
    expect_error(new_tabela("teste", campos = "teste", tipo = ".csv"))
})

cria_temp_schema <- function(arq) {
    tmp <- tempfile(fileext = ".json")
    aux <- jsonlite::read_json(arq)
    aux$uri <- sub("/schema.json", "", arq)
    jsonlite::write_json(aux, tmp, auto_unbox = TRUE)
    return(tmp)
}

test_that("Criacao de tabelas -- dado teste s/ particao", {

    # TESTE DE TABELA LOCAL ----------------------------------------------

    dir <- system.file("extdata/cpart_parquet/subbacias/", package = "dbinterface")
    arq <- file.path(dir, "schema.json")

    # para que os testes de composicao de banco funcionem apos instalacao do pacote em qualquer
    # ambiente, as uris de tabelas precisaram ser flexibilizadas para caminhos relativos.
    # O pacote consegue controlar isso ao compor o schema do banco completo, mas nao ao criar
    # tabelas isoladas. A solucao para este teste rodar adequadamente e criar uma copia temporaria
    # do arquivo de schema no qual uri e o caminho completo
    arq <- cria_temp_schema(arq)

    tabela1 <- schema2tabela(arq)

    expect_equal(class(tabela1), c("tabela_local", "tabela"))
    expect_equal(attr(tabela1, "uri"), dir)
    expect_equal(attr(tabela1, "tipo_arquivo"), ".parquet.gzip")
    expect_equal(attr(tabela1, "reader_func"), inner_reader_parquet_gzip)

    master <- attr(tabela1, "master")
    expect_equal(nrow(master), 1)
    expect_equal(colnames(master), "tabela")

    null <- file.remove(arq)
})

test_that("Criacao de tabelas -- dado teste c/ particao", {

    # TESTE DE TABELA LOCAL ----------------------------------------------

    dir <- system.file("extdata/cpart_parquet/vazoes/", package = "dbinterface")
    arq <- file.path(dir, "schema.json")

    # para que os testes de composicao de banco funcionem apos instalacao do pacote em qualquer
    # ambiente, as uris de tabelas precisaram ser flexibilizadas para caminhos relativos.
    # O pacote consegue controlar isso ao compor o schema do banco completo, mas nao ao criar
    # tabelas isoladas. A solucao para este teste rodar adequadamente e criar uma copia temporaria
    # do arquivo de schema no qual uri e o caminho completo
    arq <- cria_temp_schema(arq)

    tabela1 <- schema2tabela(arq)

    expect_equal(class(tabela1), c("tabela_local", "tabela"))
    expect_equal(attr(tabela1, "uri"), dir)
    expect_equal(attr(tabela1, "tipo_arquivo"), ".parquet.gzip")
    expect_equal(attr(tabela1, "reader_func"), inner_reader_parquet_gzip)

    master <- attr(tabela1, "master")
    expect_equal(nrow(master), 2)
    expect_equal(colnames(master), c("codigo", "tabela"))
    expect_equal(master$codigo, c("AVERMELHA", "BAIXOIG"))

    null <- file.remove(arq)
})

test_that("lista_conteudo local retorna ordem de bytes", {

    cand <- c("en_US.UTF-8", "pt_BR.UTF-8", "en_US.utf8", "pt_BR.utf8")
    ok <- cand[vapply(cand, function(l) {
        old <- Sys.getlocale("LC_COLLATE")
        on.exit(Sys.setlocale("LC_COLLATE", old))
        suppressWarnings(nzchar(Sys.setlocale("LC_COLLATE", l)))
    }, logical(1))]
    skip_if(length(ok) == 0, "nenhum locale de collation nao-C disponivel")
    withr::local_collate(ok[1])

    dir <- withr::local_tempdir()
    file.create(file.path(dir, c("a.parquet", "B.parquet")))
    tab <- structure(list(), uri = dir, class = c("tabela_local", "tabela"))

    expect_identical(lista_conteudo(tab), c("B.parquet", "a.parquet"))
})

test_that("lista_conteudo s3 retorna ordem de bytes", {

    skip_if_not_installed("aws.s3")
    withr::local_options(list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ))
    withr::local_envvar(c(AWS_S3_ENDPOINT = NA))
    local_mocked_bindings(
        get_bucket = function(...) {
            list(list(Key = "dir/tab/a.parquet"), list(Key = "dir/tab/B.parquet"))
        },
        .package = "aws.s3"
    )
    tab <- structure(list(), uri = "s3://bucket/dir/tab", class = c("tabela_s3", "tabela"))

    expect_identical(lista_conteudo(tab), c("B.parquet", "a.parquet"))
})
