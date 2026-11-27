withr::local_envvar(
    c(
        AWS_ACCESS_KEY_ID = "test",
        AWS_SECRET_ACCESS_KEY = "test",
        AWS_SESSION_TOKEN = NA,
        AWS_PROFILE = NA,
        AWS_DEFAULT_REGION = NA,
        AWS_S3_ENDPOINT = NA
    ),
    .local_envir = teardown_env()
)

withr::local_options(
    list(
        dbinterface.s3.endpoint = NULL,
        dbinterface.s3.region = NULL,
        dbinterface.s3.use_https = NULL
    ),
    .local_envir = teardown_env()
)

dbinterface::use_s3_endpoint(endpoint = "127.0.0.1:4566", region = "", use_https = FALSE)

localstack_memo <- new.env(parent = emptyenv())

localstack_require <- function() {
    isTRUE(as.logical(Sys.getenv("DBINTERFACE_REQUIRE_LOCALSTACK", "false")))
}

localstack_skip <- function(msg) {
    if (localstack_require()) stop(msg, " (DBINTERFACE_REQUIRE_LOCALSTACK=true)", call. = FALSE)
    testthat::skip(msg)
}

localstack_reachable <- function(base_url, use_https) {
    default_port <- if (isTRUE(use_https)) 443L else 80L
    has_port <- grepl(":[0-9]+$", base_url)
    port <- if (has_port) as.integer(sub("^.*:", "", base_url)) else default_port
    con <- tryCatch(
        suppressWarnings(
            socketConnection(
                sub(":[0-9]+$", "", base_url), port, open = "r+b", blocking = TRUE, timeout = 1
            )
        ),
        error = function(e) NULL
    )
    if (is.null(con)) return(FALSE)
    close(con)
    TRUE
}

localstack_seeded <- function(opts) {
    keys <- c("hidro/rodadas-smap/sintetico/schema.json", "hidro/rodadas-smap/modelos/schema.json")
    found <- vapply(keys, function(k) {
        args <- c(list(object = k, bucket = "ons-pem-historico"), opts)
        isTRUE(tryCatch(do.call(aws.s3::object_exists, args), error = function(e) FALSE))
    }, logical(1))
    all(found)
}

localstack_verdict <- function(opts) {
    if (!localstack_reachable(opts$base_url, opts$use_https)) return("unreachable")
    if (localstack_seeded(opts)) "seeded" else "unseeded"
}

skip_if_no_localstack <- function() {
    if (!requireNamespace("aws.s3", quietly = TRUE)) localstack_skip("aws.s3 nao instalado")
    opts <- s3_endpoint_opts()
    if (is.null(opts$base_url)) localstack_skip("endpoint S3 nao configurado")
    memo_key <- paste(opts$base_url, isTRUE(opts$use_https))
    if (is.null(localstack_memo[[memo_key]])) {
        localstack_memo[[memo_key]] <- localstack_verdict(opts)
    }
    verdict <- localstack_memo[[memo_key]]
    if (verdict == "unreachable") {
        localstack_skip(paste0("LocalStack inacessivel em ", opts$base_url))
    }
    if (verdict == "unseeded") {
        stop(
            "LocalStack alcancavel em ", opts$base_url,
            " mas nao semeado (bucket ons-pem-historico); ",
            "rode docker compose -f dev/localstack/docker-compose.yml up -d --wait",
            call. = FALSE
        )
    }
    invisible(TRUE)
}
