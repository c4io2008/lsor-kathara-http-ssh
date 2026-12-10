#!/bin/bash
echo "=== NGINX config test ==="
nginx -t
echo "=== Ultimas entradas em /var/log/nginx/lsor_access.log ==="
tail -n 20 /var/log/nginx/lsor_access.log 2>/dev/null || echo "(sem registros ainda)"
