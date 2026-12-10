#!/bin/bash
# Testes internos - executar a partir do dispositivo 'admin' (LAN 10.10.2.10)

FAILS=0

echo "=========================================="
echo "  TESTES INTERNOS (admin -> DMZ)"
echo "=========================================="

# T1: pagina inicial NGINX via IP privado
RES_T1=$(curl -sS --max-time 5 -w "\n%{http_code}" http://10.10.1.80/ 2>&1)
CODE_T1=$(echo "$RES_T1" | tail -n1)
BODY_T1=$(echo "$RES_T1" | sed '$d')
if [ "$CODE_T1" = "200" ] && echo "$BODY_T1" | grep -q "Caio Henrique" && echo "$BODY_T1" | grep -q "Nicole Emanuele"; then
    echo "T1: OK - HTTP 200 e pagina inicial exibe Caio Henrique e Nicole Emanuele."
else
    echo "T1: FALHOU - Esperado HTTP 200 com nomes da dupla; obtido HTTP '$CODE_T1'."
    FAILS=$((FAILS + 1))
fi

# T2: endpoint JSON /api/status
RES_T2=$(curl -sS --max-time 5 -w "\n%{http_code}" http://10.10.1.80/api/status 2>&1)
CODE_T2=$(echo "$RES_T2" | tail -n1)
BODY_T2=$(echo "$RES_T2" | sed '$d')
if [ "$CODE_T2" = "200" ] && echo "$BODY_T2" | jq -e '.status == "ok"' >/dev/null 2>&1; then
    echo "T2: OK - HTTP 200 e JSON valido em /api/status: $BODY_T2"
else
    echo "T2: FALHOU - Esperado HTTP 200 com JSON valido; obtido HTTP '$CODE_T2' e corpo '$BODY_T2'."
    FAILS=$((FAILS + 1))
fi

# T3: caminho inexistente -> 404 personalizada
RES_T3=$(curl -sS --max-time 5 -w "\n%{http_code}" http://10.10.1.80/caminho-inexistente 2>&1)
CODE_T3=$(echo "$RES_T3" | tail -n1)
BODY_T3=$(echo "$RES_T3" | sed '$d')
if [ "$CODE_T3" = "404" ] && echo "$BODY_T3" | grep -q "404" && echo "$BODY_T3" | grep -q "Caio Henrique"; then
    echo "T3: OK - HTTP 404 com pagina personalizada da dupla."
else
    echo "T3: FALHOU - Esperado HTTP 404 personalizado; obtido HTTP '$CODE_T3'."
    FAILS=$((FAILS + 1))
fi

# T4: SSH com chave publica (sem senha)
OUT_T4=$(ssh -n -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=5 caionicole@10.10.1.22 hostname 2>&1)
RC_T4=$?
if [ $RC_T4 -eq 0 ] && [ "$(echo "$OUT_T4" | tr -d '\r\n')" = "bastion" ]; then
    echo "T4: OK - SSH por chave autenticou sem senha e retornou hostname 'bastion'."
else
    echo "T4: FALHOU - Esperado hostname 'bastion' com codigo 0; obtido rc=$RC_T4 saida='$OUT_T4'."
    FAILS=$((FAILS + 1))
fi

# T5: SSH sem chave publica (deve recusar com Permission denied (publickey))
OUT_T5=$(ssh -n -o PubkeyAuthentication=no -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=5 caionicole@10.10.1.22 hostname 2>&1)
RC_T5=$?
if [ $RC_T5 -ne 0 ] && echo "$OUT_T5" | grep -q "Permission denied (publickey"; then
    echo "T5: OK - SSH sem chave recusado corretamente: $(echo "$OUT_T5" | tr '\r\n' ' ')"
else
    echo "T5: FALHOU - Esperado 'Permission denied (publickey)'; obtido rc=$RC_T5 saida='$OUT_T5'."
    FAILS=$((FAILS + 1))
fi

echo "------------------------------------------"
if [ $FAILS -eq 0 ]; then
    echo "Resumo internos: 5/5 testes passaram."
    exit 0
else
    echo "Resumo internos: $FAILS teste(s) falharam."
    exit 1
fi
