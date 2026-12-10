FROM kathara/base

LABEL maintainer="Caio Henrique & Nicole Emanuele" \
      description="Servidor HTTP NGINX customizado para o laboratorio Kathara LSOR" \
      version="1.0"

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        nginx && \
    rm -rf /var/lib/apt/lists/* && \
    rm -f /etc/nginx/sites-enabled/default /var/www/html/index*.html

COPY site/ /var/www/lsor/
COPY lsor-site.conf /etc/nginx/sites-available/lsor-site.conf

RUN ln -sf /etc/nginx/sites-available/lsor-site.conf /etc/nginx/sites-enabled/lsor-site.conf && \
    chown -R www-data:www-data /var/www/lsor && \
    nginx -t

EXPOSE 80
