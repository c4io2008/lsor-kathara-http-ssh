#!/bin/bash
set -euo pipefail

# Limpa regras e chains anteriores
iptables -F
iptables -t nat -F
iptables -X

# Politicas padrao: FORWARD DROP (whitelist explicita)
iptables -P INPUT ACCEPT
iptables -P OUTPUT ACCEPT
iptables -P FORWARD DROP

# 1. Permite trafego de retorno de conexoes estabelecidas ou relacionadas
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# 2. Internet (eth0) -> DMZ (eth1): apenas HTTP (web:80) e SSH (bastion:22 via DNAT)
iptables -A FORWARD -i eth0 -o eth1 -d 10.10.1.80 -p tcp --dport 80 -m conntrack --ctstate NEW -j ACCEPT
iptables -A FORWARD -i eth0 -o eth1 -d 10.10.1.22 -p tcp --dport 22 -m conntrack --ctstate NEW -j ACCEPT

# 3. LAN (eth2) -> DMZ (eth1): administracao interna de web e bastion
iptables -A FORWARD -i eth2 -o eth1 -m conntrack --ctstate NEW -j ACCEPT

# 4. LAN (eth2) -> Internet (eth0): acesso externo com MASQUERADE
iptables -A FORWARD -i eth2 -o eth0 -m conntrack --ctstate NEW -j ACCEPT

# 5. DNAT da Internet (eth0) para servicos na DMZ
iptables -t nat -A PREROUTING -i eth0 -p tcp --dport 80 -j DNAT --to-destination 10.10.1.80:80
iptables -t nat -A PREROUTING -i eth0 -p tcp --dport 2222 -j DNAT --to-destination 10.10.1.22:22

# 6. MASQUERADE para a LAN sair pela eth0
iptables -t nat -A POSTROUTING -s 10.10.2.0/24 -o eth0 -j MASQUERADE

# 7. Bonus (+10): interface bridged do Kathara (eth3) para publicar porta 8080 do host -> web:80
BRIDGED_IFACE=$(ip -o -4 addr show | awk '$2 ~ /^eth[0-9]+$/ && $2 != "eth0" && $2 != "eth1" && $2 != "eth2" {print $2; exit}')
if [ -n "${BRIDGED_IFACE:-}" ]; then
    iptables -A FORWARD -i "$BRIDGED_IFACE" -o eth1 -d 10.10.1.80 -p tcp --dport 80 -m conntrack --ctstate NEW -j ACCEPT
    iptables -t nat -A PREROUTING -i "$BRIDGED_IFACE" -p tcp --dport 80 -j DNAT --to-destination 10.10.1.80:80
fi
