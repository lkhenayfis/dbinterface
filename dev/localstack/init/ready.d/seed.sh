#!/usr/bin/env bash
set -euo pipefail

awslocal s3 mb s3://ons-pem-historico
awslocal s3 cp --recursive /fixtures/cpart_parquet/ s3://ons-pem-historico/hidro/rodadas-smap/sintetico/
awslocal s3 cp --recursive /fixtures/models-db/ s3://ons-pem-historico/hidro/rodadas-smap/modelos/
