#!/bin/bash
# Testes externos - executar a partir do dispositivo 'ext' (Internet 203.0.113.50)

FAILS=0

echo "=========================================="
echo "  TESTES EXTERNOS (ext -> gw -> DMZ)"
echo "=========================================="

# T6: HTTP externo via DNAT (203.0.113.1:80 -> 10.10.1.80:80)
RES_T6=$(curl -sS --max-time 5 -w "\n%{http_code}" http://203.0.113.1/ 2>&1)
CODE_T6=$(echo "$RES_T6" | tail -n1)
BODY_T6=$(echo "$RES_T6" | sed '$d')
if [ "$CODE_T6" = "200" ] && echo "$BODY_T6" | grep -q "Caio Henrique" && echo "$BODY_T6" | grep -q "Nicole Emanuele"; then
    echo "T6: OK - HTTP 200 via DNAT (203.0.113.1) retornando a mesma pagina da dupla."
else
    echo "T6: FALHOU - Esperado HTTP 200 via DNAT; obtido HTTP '$CODE_T6'."
    FAILS=$((FAILS + 1))
fi

# T7: SSH externo via DNAT (203.0.113.1:2222 -> 10.10.1.22:22)
OUT_T7=$(ssh -n -p 2222 -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=5 caionicole@203.0.113.1 hostname 2>&1)
RC_T7=$?
if [ $RC_T7 -eq 0 ] && [ "$(echo "$OUT_T7" | tr -d '\r\n')" = "bastion" ]; then
    echo "T7: OK - SSH na porta 2222 via DNAT retornou hostname 'bastion'."
else
    echo "T7: FALHOU - Esperado hostname 'bastion' via porta 2222; obtido rc=$RC_T7 saida='$OUT_T7'."
    FAILS=$((FAILS + 1))
fi

# T8: NMAP completo em 203.0.113.1 - apenas portas 80 e 2222 devem estar abertas
NMAP_OUT=$(nmap -Pn -p- 203.0.113.1 2>&1)
OPEN_PORTS=$(echo "$NMAP_OUT" | grep -E "^[0-9]+/tcp\s+open" | awk '{print $1}' | sort | tr '\n' ' ' | sed 's/ $//')
if [ "$OPEN_PORTS" = "2222/tcp 80/tcp" ]; then
    echo "T8: OK - NMAP encontrou exatamente as portas 80/tcp e 2222/tcp abertas."
else
    echo "T8: FALHOU - Esperado apenas '2222/tcp 80/tcp' abertas; encontrado '$OPEN_PORTS'."
    FAILS=$((FAILS + 1))
fi

# T9: Tentativa de ping a IP privado 10.10.1.80 deve falhar
OUT_T9=$(ping -c 2 -W 2 10.10.1.80 2>&1)
RC_T9=$?
if [ $RC_T9 -ne 0 ]; then
    echo "T9: OK - Ping para 10.10.1.80 falhou conforme esperado (IP privado inacessivel da Internet)."
else
    echo "T9: FALHOU - Ping para IP privado 10.10.1.80 teve sucesso indevido."
    FAILS=$((FAILS + 1))
fi

echo "------------------------------------------"
echo "Saida completa do NMAP (T8):"
echo "$NMAP_OUT"
echo "------------------------------------------"

if [ $FAILS -eq 0 ]; then
    echo "Resumo externos: 4/4 testes passaram."
    exit 0
else
    echo "Resumo externos: $FAILS teste(s) falharam."
    exit 1
fi
