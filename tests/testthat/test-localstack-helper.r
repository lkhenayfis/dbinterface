open_server_socket <- function(attempts = 5L) {
    port <- sample(49152:65535, 1)
    if (attempts == 1L) return(list(srv = serverSocket(port), port = port))
    tryCatch(
        list(srv = serverSocket(port), port = port),
        error = function(e) open_server_socket(attempts - 1L)
    )
}

local_listening_endpoint <- function(env = parent.frame()) {
    server <- open_server_socket()
    withr::defer(close(server$srv), envir = env)
    withr::defer(rm(list = ls(localstack_memo), envir = localstack_memo), envir = env)
    paste0("127.0.0.1:", server$port)
}

test_that("Testa skip_if_no_localstack -- porta fechada sem flag pula", {

    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = NA))
    withr::local_options(list(dbinterface.s3.endpoint = "127.0.0.1:1"))

    expect_condition(skip_if_no_localstack(), class = "skip")
})

test_that("Testa skip_if_no_localstack -- porta fechada com flag levanta erro", {

    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = "true"))
    withr::local_options(list(dbinterface.s3.endpoint = "127.0.0.1:1"))

    expect_error(skip_if_no_localstack(), "DBINTERFACE_REQUIRE_LOCALSTACK")
})

test_that("Testa skip_if_no_localstack -- sem endpoint configurado pula", {

    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = NA, AWS_S3_ENDPOINT = NA))
    withr::local_options(list(dbinterface.s3.endpoint = NULL))

    expect_condition(skip_if_no_localstack(), class = "skip")
})

test_that("Testa skip_if_no_localstack -- alcancavel e nao semeado sempre falha", {

    skip_if_not_installed("aws.s3")
    withr::local_options(list(dbinterface.s3.endpoint = local_listening_endpoint()))
    local_mocked_bindings(object_exists = function(...) FALSE, .package = "aws.s3")

    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = NA))
    expect_error(skip_if_no_localstack(), "nao semeado")

    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = "true"))
    expect_error(skip_if_no_localstack(), "nao semeado")
})

test_that("Testa skip_if_no_localstack -- alcancavel e semeado memoriza o veredito", {

    skip_if_not_installed("aws.s3")
    withr::local_envvar(c(DBINTERFACE_REQUIRE_LOCALSTACK = NA))
    withr::local_options(list(dbinterface.s3.endpoint = local_listening_endpoint()))
    n <- 0
    local_mocked_bindings(
        object_exists = function(...) {
            n <<- n + 1
            TRUE
        },
        .package = "aws.s3"
    )

    expect_invisible(skip_if_no_localstack())
    expect_invisible(skip_if_no_localstack())
    expect_identical(n, 2)
})

test_that("Testa setup localstack -- credenciais e endpoint do setup", {

    expect_identical(
        s3_endpoint_opts(),
        list(base_url = "127.0.0.1:4566", region = "", use_https = FALSE)
    )
    expect_identical(Sys.getenv("AWS_ACCESS_KEY_ID"), "test")
    expect_identical(Sys.getenv("AWS_SECRET_ACCESS_KEY"), "test")
    ambient <- c("AWS_SESSION_TOKEN", "AWS_PROFILE", "AWS_DEFAULT_REGION", "AWS_S3_ENDPOINT")
    expect_identical(unname(Sys.getenv(ambient, unset = NA)), rep(NA_character_, 4))
})
