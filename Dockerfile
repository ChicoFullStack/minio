FROM golang:1.23-alpine AS builder

WORKDIR /src

RUN apk add --no-cache git ca-certificates curl

COPY go.mod go.sum ./
RUN go mod download

COPY . .

ENV CGO_ENABLED=0
ENV GO111MODULE=on
RUN go build -trimpath -tags kqueue \
    -ldflags "-s -w \
      -X github.com/minio/minio/cmd.Version=2024-11-07T00:52:20Z \
      -X github.com/minio/minio/cmd.ReleaseTag=RELEASE.2024-11-07T00-52-20Z \
      -X github.com/minio/minio/cmd.CommitID=cefc43e4daa4cbb490ef6726ea374e26a93eb85e \
      -X github.com/minio/minio/cmd.ShortCommitID=cefc43e4daa4 \
      -X github.com/minio/minio/cmd.CopyrightYear=2024" \
    -o /go/bin/minio .

FROM alpine:3.20

RUN apk add --no-cache ca-certificates curl jq bash && \
    mkdir -p /data

COPY --from=builder /go/bin/minio /usr/bin/minio
COPY dockerscripts/docker-entrypoint.sh /usr/bin/docker-entrypoint.sh

# Script de compatibilidade mc ready para healthchecks
RUN echo '#!/bin/sh' > /usr/bin/mc && \
    echo 'if [ "$1" = "ready" ]; then' >> /usr/bin/mc && \
    echo '  curl -sf http://localhost:9000/minio/health/ready >/dev/null 2>&1 || curl -sf http://localhost:9000/minio/health/live >/dev/null 2>&1 || exit 1' >> /usr/bin/mc && \
    echo '  exit 0' >> /usr/bin/mc && \
    echo 'fi' >> /usr/bin/mc && \
    echo 'exec /usr/bin/minio "$@"' >> /usr/bin/mc && \
    chmod +x /usr/bin/minio /usr/bin/docker-entrypoint.sh /usr/bin/mc

ENV MINIO_CONFIG_ENV_FILE=config.env

EXPOSE 9000 9001
VOLUME ["/data"]

ENTRYPOINT ["/usr/bin/docker-entrypoint.sh"]
CMD ["server", "/data", "--console-address", ":9001"]

