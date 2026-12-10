FROM kathara/base

LABEL maintainer="Caio Henrique & Nicole Emanuele" \
      description="Imagem de cliente/ferramentas de rede (NMAP + utilitarios) para o laboratorio Kathara LSOR" \
      version="1.0"

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        nmap \
        jq \
        dnsutils && \
    rm -rf /var/lib/apt/lists/*
