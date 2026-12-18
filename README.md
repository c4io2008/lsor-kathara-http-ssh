# Serviços de Rede no Kathará: Publicação Segura com HTTP (NGINX), SSH (OpenSSH) e Firewall/NAT

Projeto prático da trilha **Serviços de Rede no Linux: HTTP e SSH**, implementando um laboratório reproduzível no **Kathará** com segmentação em três domínios de colisão (`inet`, `dmz`, `lan`), publicação externa via **DNAT**, isolamento com firewall stateful (`FORWARD DROP`), endurecimento de **OpenSSH** e servidor **NGINX** customizado.

## Integrantes da Dupla

- **Caio Henrique** (`c4io2008` / Docker Hub: `c4iozer4`)
- **Nicole Emanuele**

---

## Imagens Customizadas no Docker Hub

- **Servidor Web (NGINX):** [`c4iozer4/lsor-web:1.0`](https://hub.docker.com/r/c4iozer4/lsor-web) — construída a partir de `kathara/base`, instala o `nginx` e embute via `COPY` o site estático da dupla (`/var/www/lsor/`) e o server block exclusivo (`/etc/nginx/sites-available/lsor-site.conf`).
- **Cliente / Ferramentas (NMAP, jq, curl, ssh):** [`c4iozer4/lsor-tools:1.0`](https://hub.docker.com/r/c4iozer4/lsor-tools) — construída a partir de `kathara/base`, adiciona `nmap`, `jq` e `dnsutils` para auditoria e testes automatizados em `admin` e `ext`.

---

## Visão de Pássaro: 5W1H de HTTP e SSH

### HTTP (Hypertext Transfer Protocol)

| Pergunta | Resposta |
|---|---|
| **What (O quê?)** | Protocolo da camada de aplicação (modelo cliente-servidor, stateless) usado para transferência de recursos web (HTML, JSON, etc.) sobre TCP. |
| **Why (Por quê?)** | Padronizar a publicação de páginas e APIs (`/` e `/api/status`) para qualquer navegador ou cliente CLI (`curl`). |
| **Where (Onde?)** | No servidor `web` (`10.10.1.80:80`) na `dmz`, acessível internamente pela `lan` e externamente via DNAT no `gw` (`203.0.113.1:80` e porta bônus `8080` do host). |
| **When (Quando?)** | Sempre que um cliente realiza requisições `GET` para consumir o portal ou verificar a saúde da aplicação (`/api/status`). |
| **Who (Quem?)** | Clientes externos (`ext`, navegadores na rede local no bônus) e o administrador interno (`admin`), servidos pelo daemon **NGINX**. |
| **How (Como?)** | Requisições HTTP/1.1 em texto claro na porta TCP 80 roteadas pelo `gw` com DNAT (preservando o IP de origem do cliente no log de acesso exclusivo). |

### SSH (Secure Shell)

| Pergunta | Resposta |
|---|---|
| **What (O quê?)** | Protocolo criptográfico de camada de aplicação para administração remota segura e execução de comandos em shell sobre canal cifrado. |
| **Why (Por quê?)** | Substituir protocolos em texto claro (como Telnet), garantindo confidencialidade, integridade e autenticação forte sem expor senhas. |
| **Where (Onde?)** | No servidor `bastion` (`10.10.1.22:22`) na `dmz`, publicado externamente via porta `2222` no `gw` (`203.0.113.1:2222 -> 10.10.1.22:22`). |
| **When (Quando?)** | Durante tarefas de administração remota a partir da estação `admin` (`lan`) ou de acesso externo autorizado (`ext`). |
| **Who (Quem?)** | Exclusivamente o usuário `caionicole` (`AllowUsers caionicole`), com login de `root` bloqueado (`PermitRootLogin no`). |
| **How (Como?)** | Daemon **OpenSSH** endurecido (`/etc/ssh/sshd_config.d/99-bastion.conf`) com autenticação apenas por chave pública Ed25519 e chaves de host geradas a cada boot (`ssh-keygen -A`). |

---

## Topologia e Tabela de Endereçamento

```text
  [ext] (203.0.113.50/24)
     | eth0 (inet)
     |
  [gw]  eth0: 203.0.113.1/24 (inet)
        eth3: Docker bridge (bônus host:8080 -> gw:80)
     |------------------------+
     | eth1 (dmz)             | eth2 (lan)
  10.10.1.1/24             10.10.2.1/24
     |                        |
     +---> [web] 10.10.1.80   +---> [admin] 10.10.2.10
     +---> [bastion] 10.10.1.22
```

| Dispositivo | Interface → Domínio | Endereço | Rota Padrão | Imagem | Função |
|---|---|---|---|---|---|
| `ext` | `eth0 → inet` | `203.0.113.50/24` | Não tem | `c4iozer4/lsor-tools:1.0` | Cliente simulado na "Internet" |
| `gw` | `eth0 → inet`<br>`eth1 → dmz`<br>`eth2 → lan`<br>`eth3 → bridge (bônus)` | `203.0.113.1/24`<br>`10.10.1.1/24`<br>`10.10.2.1/24`<br>DHCP Docker (`8080:80/tcp`) | Bônus bridged | `kathara/base` | Roteador, DNAT/MASQUERADE e Firewall (`FORWARD DROP`) |
| `web` | `eth0 → dmz` | `10.10.1.80/24` | `via 10.10.1.1` | `c4iozer4/lsor-web:1.0` | Servidor HTTP (NGINX) |
| `bastion` | `eth0 → dmz` | `10.10.1.22/24` | `via 10.10.1.1` | `kathara/base` | Servidor SSH (OpenSSH endurecido) |
| `admin` | `eth0 → lan` | `10.10.2.10/24` | `via 10.10.2.1` | `c4iozer4/lsor-tools:1.0` | Estação do administrador |

---

## Escolhas de Implementação e Segurança (Visão de Peixe)

### Firewall e NAT no `gw` (`gw/etc/iptables/rules.sh`)
- **Política `FORWARD DROP`:** todo tráfego atravessando o roteador é bloqueado por padrão, liberando apenas o mínimo necessário:
  - `ESTABLISHED,RELATED` para retorno de conexões autorizadas;
  - `eth0 (inet) → eth1 (dmz)` apenas para `10.10.1.80:80` (HTTP) e `10.10.1.22:22` (SSH);
  - `eth2 (lan) → eth1 (dmz)` para administração interna;
  - `eth2 (lan) → eth0 (inet)` com `MASQUERADE` em `POSTROUTING` para saída da LAN;
  - A `dmz` não pode iniciar conexões para a `lan` nem para a `inet`.
- **Preservação do IP de origem (T10):** não aplicamos `MASQUERADE` no tráfego `inet → dmz`. Como o `web` possui rota padrão `via 10.10.1.1`, o `DNAT` preserva o IP original do cliente (`203.0.113.50`), que aparece corretamente em `/var/log/nginx/lsor_access.log`.
- **Bônus (`+10` — Internet real):** `gw[bridged]="true"` e `gw[port]="8080:80/tcp"` conectam o `gw` à bridge padrão do Docker na interface `eth3` (identificada dinamicamente em `rules.sh` como a interface além de `eth0..eth2`). Adicionamos `PREROUTING -i eth3 -p tcp --dport 80 -j DNAT --to-destination 10.10.1.80:80` e o respectivo `FORWARD`, permitindo acesso via `http://<IP-do-host>:8080`.

### Gerenciamento de Chaves SSH (`bastion`, `admin`, `ext`)
- **Escolha adotada:** versionamos pares de chaves **Ed25519 dedicados exclusivamente ao laboratório** para `admin` (`admin/root/.ssh/id_ed25519`) e `ext` (`ext/root/.ssh/id_ed25519`), com as respectivas chaves públicas em `bastion/home/caionicole/.ssh/authorized_keys` e permissões corrigidas no boot (`chmod 700` / `600`).
- **Justificativa:** garante zero condição de corrida no boot dos containers e funcionamento determinístico mesmo quando o cenário é iniciado com `kathara lstart --no-shared` (ou em hosts Windows/Docker Desktop onde o compartilhamento de pasta `/shared` exige aprovação interativa).
- **Riscos e mitigação:** versionar chaves privadas em um repositório Git público comprometeria a confidencialidade em um ambiente real, pois qualquer pessoa com acesso ao histórico do Git poderia se autenticar com a chave. Por isso, estas chaves são exclusivas deste laboratório descartável, jamais reutilizadas em outros sistemas, e as **chaves de host do servidor `bastion` nunca são versionadas nem embutidas em imagem** — o `bastion.startup` remove as chaves pré-existentes de `/etc/ssh/ssh_host_*` e gera um novo conjunto único a cada boot com `ssh-keygen -A`.

---

## Como Executar o Laboratório

### Pré-requisitos
- Docker em execução
- Kathará instalado

### 1. Clonar e subir o cenário
```bash
git clone https://github.com/c4io2008/lsor-kathara-http-ssh.git
cd lsor-kathara-http-ssh
kathara lstart
```
*(Em ambientes Windows sem compartilhamento de pasta habilitado para `/shared`, utilize `kathara lstart --no-shared`.)*

### 2. Executar os testes automatizados (E2)

**Testes internos (`T1`–`T5` a partir do `admin`):**
```bash
kathara exec admin bash < testes/internos.sh
```

**Testes externos (`T6`–`T9` a partir do `ext`):**
```bash
kathara exec ext bash < testes/externos.sh
```

**Verificar preservação de IP no log do NGINX (`T10`):**
```bash
kathara exec web cat /var/log/nginx/lsor_access.log
```

**Testar o Bônus (`T11`) a partir do navegador no host ou outro dispositivo na mesma rede:**
- Localmente: `http://localhost:8080/`
- Outro dispositivo / celular: `http://<IP-do-host>:8080/`

### 3. Capturar tráfego no `gw` (HTTP em texto claro vs SSH cifrado)
```bash
# HTTP em texto claro (porta 80)
kathara exec gw tcpdump -i eth0 -w /tmp/http_texto_claro.pcap tcp port 80
# (em outro terminal, rodar no ext: curl http://203.0.113.1/)

# SSH cifrado (porta 2222)
kathara exec gw tcpdump -i eth0 -w /tmp/ssh_cifrado.pcap tcp port 2222
# (em outro terminal, rodar no ext: ssh -p 2222 caionicole@203.0.113.1 hostname)
```

### 4. Derrubar o laboratório
```bash
kathara lclean
```

---

## Estrutura do Repositório

```text
.
├── lab.conf
├── ext.startup  gw.startup  web.startup  bastion.startup  admin.startup
├── gw/
│   └── etc/iptables/rules.sh
├── web/
│   └── usr/local/bin/check-web.sh
├── bastion/
│   ├── etc/ssh/sshd_config.d/99-bastion.conf
│   └── home/caionicole/.ssh/authorized_keys
├── admin/
│   └── root/.ssh/id_ed25519(.pub)
├── ext/
│   └── root/.ssh/id_ed25519(.pub)
├── imagens/
│   ├── lsor-web/
│   │   ├── Dockerfile
│   │   ├── lsor-site.conf
│   │   └── site/{index.html,404.html}
│   └── lsor-tools/
│       └── Dockerfile
├── testes/
│   ├── internos.sh
│   └── externos.sh
├── evidencias/
│   ├── testes_internos.txt
│   ├── testes_externos.txt
│   ├── nmap_externo.txt
│   ├── web_access_log_t10.txt
│   ├── t11_bonus_8080.txt
│   ├── http_texto_claro.pcap
│   └── ssh_cifrado.pcap
└── README.md

```
### Decisões e Aprendizados


- **Chaves de host SSH no boot:** a imagem `kathara/base` já traz chaves pré-geradas em `/etc/ssh/ssh_host_*`. Para atender ao requisito de nunca usar chaves embutidas, o `bastion.startup` remove as chaves antigas e gera novas com `ssh-keygen -A` a cada inicialização.
- **Flag `ssh -n` nos scripts de teste:** ao executar `internos.sh` e `externos.sh` via `bash < script.sh`, o comando `ssh` consumia o restante da entrada padrão (`stdin`) e interrompia o script. A solução foi usar `ssh -n` nos testes `T4`, `T5` e `T7`.
- **Interface bridged dinâmica no bônus (`8080`):** com `gw[bridged]="true"`, o Kathará cria a interface `eth3` após `eth0..eth2`. O `rules.sh` identifica essa interface automaticamente e aplica o DNAT para `10.10.1.80:80`.
- **CRLF vs LF no Windows:** scripts editados no Windows com quebra de linha CRLF falhavam no Linux (`$'\r': command not found`). Adicionamos `.gitattributes` forçando `eol=lf` para manter portabilidade entre Windows e Linux.
