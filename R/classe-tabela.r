#################################### CLASSES DE TABELA E CAMPOS ####################################

#' Construtor Da Classe \code{tabela}
#' 
#' Funcao para geracao de objetos representativos das tabelas em um determinado banco de dados
#' 
#' Esta funcao faz parte do backend do pacote \code{dbinterface}. Atraves dela e possivel 
#' especificar a estrutura de qualquer tabela regular, definindo seus campos e correspondentes 
#' tipos, particoes e outros atributos.
#' 
#' \code{no_master} existe apenas para uso com o morgana. Neste caso, e necessario criar uma conexao
#' mock para reutilizar parte da infraestrutura de composicao de queries, mas não existe necessidade
#' de tabelas mestras. Ainda mais em bancos muito extensos em que sua construcao pode ser demorada e
#' causar time-out da conexao.
#' 
#' @param nome string indicando o nome da tabela
#' @param campos lista de objetos \code{campo}. Veja \code{\link{new_campo}} para mais detalhes
#' @param uri caminho do diretorio ou bucket contendo o(s) arquivo(s) que compoe(m) a tabela
#' @param tipo_arquivo extensao do(s) arquivo(s) que compoe(m) a tabela
#' @param particoes opcional, vetor de nomes dos campos pelos quais a tabela e particionada
#' @param descricao opcional, breve descricao da tabela e o que contem
#' @param no_master booleano indicando se tabelas mestras devem ser construidas ou nao, mesmo que
#'     haja particionamento de tabela. Veja Detalhes
#' 
#' @examples 
#' 
#' # contruindo uma tabela nao particionada a partir do dado exemplo do pacote
#' # utilizando um pequeno subset de suas colunas para simplificar o exemplo
#' tab <- dbinterface:::new_tabela(
#'     nome = "subbacias",
#'     campos = list(
#'         dbinterface:::new_campo("posto", "int"),
#'         dbinterface:::new_campo("nome", "string"),
#'         dbinterface:::new_campo("codigo", "string")
#'     ),
#'     uri = system.file("extdata/cpart_parquet/subbacias/", package = "dbinterface"),
#'     tipo_arquivo = ".parquet.gzip"
#' )
#' 
#' # construindo uma tabela particionada
#' tab <- dbinterface:::new_tabela(
#'     nome = "vazoes",
#'     campos = list(
#'         dbinterface:::new_campo("data", "date"),
#'         dbinterface:::new_campo("codigo", "string"),
#'         dbinterface:::new_campo("vazao", "float")
#'     ),
#'     uri = system.file("extdata/cpart_parquet/vazoes/", package = "dbinterface"),
#'     particoes = c("codigo"),
#'     tipo_arquivo = ".parquet.gzip",
#'     descricao = "Dados de entrada de vazao observada"
#' )
#' 
#' @return objeto descritivo de uma tabela
#' 
#' @seealso Construtor externo \code{\link{schema2tabela}}. Funcao geral para acessar dados das 
#'     tabelas \code{\link{getfromdb}}

new_tabela <- function(nome, campos, uri, tipo_arquivo, particoes = NULL, descricao = NULL,
    no_master = FALSE) {

    if (missing("uri")) stop("Argumento 'uri' vazio")
    source <- ifelse(grepl("^s3://", uri), "s3", "local")

    if (missing("tipo_arquivo")) stop("Argumento 'tipo_arquivo' vazio")

    if (missing("campos")) stop("Argumento 'campos' vazio")
    if (length(names(campos)) == 0) {
        names(campos) <- vapply(campos, "[[", "nome", FUN.VALUE = character(1L))
    }

    tabela <- list(nome = nome, campos = campos, particoes = unlist(particoes))

    class(tabela) <- c(paste0("tabela_", source), "tabela")
    attr(tabela, "uri") <- uri
    attr(tabela, "tipo_arquivo") <- tipo_arquivo
    attr(tabela, "descricao") <- descricao
    attr(tabela, "reader_func") <- switch_reader_func(tipo_arquivo, source == "s3")
    if (no_master) {
        attr(tabela, "master") <- data.table()
    } else {
        attr(tabela, "master") <- build_master_unit(tabela)
    }

    return(tabela)
}

#' Construtor Externo
#' 
#' Gera objetos \code{tabela} a partir de um schema.json. Wrapper de \code{new_tabela}
#' 
#' @param schema ou uma lista de schema.json já lido ou o caminho do arquivo
#' @param no_master booleano indicando se tabelas mestras devem ser construidas ou nao, mesmo que
#'     haja particionamento de tabela. Veja Detalhes
#' 
#' @examples 
#' 
#' # Usando as mesmas tabelas exemplificadas na doc de `new_tabela`
#' arq1 <- system.file("extdata/cpart_parquet/subbacias/schema.json", package = "dbinterface")
#' tab1 <- dbinterface:::schema2tabela(arq1)
#' arq2 <- system.file("extdata/cpart_parquet/vazoes/schema.json", package = "dbinterface")
#' tab2 <- dbinterface:::schema2tabela(arq2)
#' 
#' @return objeto \code{tabela}

schema2tabela <- function(schema, no_master = FALSE) {

    if (is.character(schema)) {
        rf <- switch_reader_func("json", grepl("^s3", schema))
        schema <- rf(schema)
    }

    campos <- lapply(schema$columns, function(cc) new_campo(cc$name, cc$type))

    particoes <- if (length(schema$partitions) > 0) {
        vapply(schema$partitions, "[[", "name", FUN.VALUE = character(1L))
    } else {
        NULL
    }
    new <- new_tabela(schema$name, campos, schema$uri, schema$fileType,
        particoes, schema$description, no_master)
}

#' @export

print.tabela <- function(x, ...) {
    campos <- lapply(x$campos, function(x) {
        paste0(x$nome, cli::col_grey(" <", sub("campo_", "", class(x)[1]), ">"))
    })

    cat(cli::style_bold("Tabela: ", x$nome, "\n"))
    cat("- Conteudo:", attr(x, "descricao"), "\n")
    cat("- Campos:", paste0(campos, collapse = ", "), "\n")
}

# CAMPOS -------------------------------------------------------------------------------------------

#' Construtor Da Classe \code{campo}
#' 
#' Funcao para geracao de objetos representativos de campos em tabelas num determinado banco
#' 
#' Esta classe compoe o coracao da representacao simbolica de tabelas, utilizada dentro de 
#' \code{\link{new_tabela}} para especificacao das colunas. O argumento \code{tipo} permite detalhar
#' o tipo de dados contido neste campo, podendo ser um de:
#' 
#' \itemize{
#' \item{int}
#' \item{float}
#' \item{string}
#' \item{date}
#' \item{datetime}
#' }
#' 
#' Cada \code{tipo} de dado gera um tipo especifico de query e possui funcionalidades proprias 
#' durante o processamento de argumentos numa execucao de funcao para formar a query.
#' 
#' @param nome o nome do campo (nome da coluna na tabela)
#' @param tipo o tipo de dado contido. Veja Detalhes para os tipos suportados e suas implicacoes
#' 
#' @return Objeto da classe \code{campo} contendo especificacao de um campo qualquer
#' 
#' @seealso Construtor de tabelas \code{\link{new_tabela}} para melhor entendimento de seu uso

new_campo <- function(nome, tipo) {

    tipo <- valida_tipo_campo(tipo)
    out <- list(nome = nome)
    class(out) <- c(paste0("campo_", tipo), "campo")

    return(out)
}

valida_tipo_campo <- function(tipo) {
    suport <- c("int", "float", "string", "date", "datetime")
    if (!(tipo %in% suport)) {
        msg <- paste0("Tipo nao permitido -- deve ser um de (", paste0(suport, collapse = ", "), ")")
        stop(msg)
    }
    return(tipo)
}

# AUXILIARES ---------------------------------------------------------------------------------------

#' Listagem De Arquivos Por Tabela
#' 
#' Generica e metodos para listar os arquivos que compoem uma tabela abstrata, local ou no s3
#' 
#' @param tabela objeto de classe \code{tabela} cujos arquivos componentes devem ser listados
#' 
#' @return vetor contendo a lista de caminhos completos, local ou s3, dos arquivos que compoem 
#'     \code{tabela}

lista_conteudo <- function(tabela) UseMethod("lista_conteudo")

#' @rdname lista_conteudo

lista_conteudo.tabela_local <- function(tabela) {
    sort(list.files(attr(tabela, "uri")), method = "radix")
}

#' @rdname lista_conteudo

lista_conteudo.tabela_s3 <- function(tabela) {
    s3 <- split_uri_s3(attr(tabela, "uri"), dir = TRUE)
    out <- do.call(aws.s3::get_bucket, c(list(s3$bucket, s3$key), s3_endpoint_opts()))
    out <- unname(vapply(out, "[[", "Key", FUN.VALUE = character(1L)))
    hit <- startsWith(out, s3$key)
    out[hit] <- substring(out[hit], nchar(s3$key) + 1L)
    out <- sort(out, method = "radix")
    return(out)
}

#' Monta Tabela Mestra
#' 
#' Constroi uma tabela mestra associando particoes as entidades contendo aquele trecho
#' 
#' A tabela mestra nada mais e do que um data.table simples com duas ou mais colunas. Uma destas se
#' chamara \code{tabela} e contera o nome de um arquivo que componha a tabela abstrata. As demais
#' colunas sao nomeadas pelos campos de particionamento e conterao, a cada linha, o elemento daquele
#' campo contido na particao associada
#' 
#' O uso de tabelas mestras nao e estritamente necessario. Pela nomenclatura de particionamento,
#' seria possivel simplesmente procurar nos nomes de arquivos quais sao os que devem ser lidos. Isso
#' funciona tranquilamente quando sao mocks locais, mas no s3 demandaria listagem dos buckets toda
#' vez que uma leitura particionada ocorresse, o que nao e ideal.
#' 
#' @param tabela objeto de classe \code{tabela} para o qual construir uma mestra
#' 
#' @examples 
#' 
#' # para a tabela exemplo 'assimilacao' particionada por 'codigo' e 'dia_assimilacao'
#' arq <- system.file("extdata/cpart_parquet/ass/schema.json", package = "dbinterface")
#' tab <- dbinterface:::schema2tabela(arq)
#' 
#' mestra <- dbinterface:::build_master_unit(tab)
#' 
#' \dontrun{
#' print(mestra)
#' #>       codigo dia_assimilacao                                         tabela
#' #> 1: AVERMELHA               1 assimilacao-codigo=AVERMELHA-dia_assimilacao=1
#' #> 2: AVERMELHA               2 assimilacao-codigo=AVERMELHA-dia_assimilacao=2
#' #> 3:   BAIXOIG               1   assimilacao-codigo=BAIXOIG-dia_assimilacao=1
#' #> 4:   BAIXOIG               2   assimilacao-codigo=BAIXOIG-dia_assimilacao=2
#' }
#' 
#' @return tabela mestra

build_master_unit <- function(tabela) {

    if (is.null(tabela$particoes)) {
        master <- data.table(tabela = tabela$nome)
        return(master)
    }

    arqs <- lista_conteudo(tabela)
    arqs <- sub("\\..*", "", arqs)
    arqs <- arqs[arqs != "schema"]

    ll <- lapply(tabela$particoes, function(x) {
        re <- regexpr(paste0("(?<=", x, "=)(.*?)(?=(-|\\Z))"), arqs, perl = TRUE)
        regmatches(arqs, re)
    })
    names(ll) <- tabela$particoes

    master <- cbind(as.data.table(ll), tabela = arqs)

    return(master)
}
