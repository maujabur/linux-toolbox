# esp-recover

Uma tentativa para sair do modo download da ROM no **ESP32-S3 com USB Serial/JTAG nativo** (303a:1001). Use no Linux com sysfs, Bash, lsof, Python 3 e esptool 4.14.x ou 5.x no ambiente ativo. Não requer instalação da ferramenta, sudo ou acesso à rede.

## Uso

Confirme o modelo da placa, a entrada prévia em download e os botões BOOT e RESET soltos. Feche monitores e reserve a porta. Ative o ambiente Python existente do ESP-IDF e execute na raiz do repositório.

```bash
ls -l /dev/serial/by-id/
PORTA=/dev/serial/by-id/ID_EXATO_DA_PLACA
scripts/esp-recover.sh --dry-run "$PORTA"
```

Substitua o exemplo pelo link exato. Confira serial USB, tty e comando. O ensaio lê metadados e verifica a disponibilidade sem abrir a serial. Se estiver tudo correto, execute uma vez.

```bash
scripts/esp-recover.sh "$PORTA"
```

É necessário acesso de leitura e escrita ao tty. O lsof só enxerga os processos permitidos ao usuário e a checagem não reserva o dispositivo. O VID/PID é compartilhado por vários chips. O comando fixa `--chip esp32s3` e depende da identificação da ROM pelo esptool. Não use com outras famílias, adaptadores UART, USB-OTG ou Secure Download (pode haver fallback para RTS).

A ferramenta usa `read_mac` com `--before no_reset --after watchdog_reset` em 4.14.x e `read-mac` com `--before no-reset --after watchdog-reset` em [5.x](https://docs.espressif.com/projects/esptool/en/latest/esp32s3/esptool/advanced-options.html). Uma chamada, uma tentativa de conexão, sem stub. A biblioteca pode sincronizar mais de uma vez e identificar a flash. Não há comando de programação ou apagamento. A abertura CDC pode afetar as linhas de controle.

## Resultado da execução real

| Código | Interpretação |
|---|---|
| 0 | esptool informou watchdog e terminou com sucesso. Mesmo caminho físico e serial USB com novo devnum em cerca de 5 s. O tty pode mudar. |
| 2 | Pré-condição não atendida. Confira argumentos, ambiente, acesso e ocupação. |
| 3 | Falha do esptool ou mensagem de watchdog ausente. O reset pode ter ocorrido. |
| 4 | Watchdog informado, mas retorno USB ausente ou identidade divergente. |

**O boot da aplicação continua sem verificação.** Após sucesso, aguarde a inicialização e faça uma prova funcional externa específica da aplicação. Em falha, inspecione a saída e a enumeração antes de decidir sobre intervenção física. Evite repetição automática. O reset perde estado volátil e não pode ser desfeito. A ferramenta não modifica a instalação.

## Validação

`bash tests/run.sh esp_recover` simula as duas grafias, os erros e a reenumeração sem hardware. O [relatório M003-J](https://github.com/maujabur/embedded-9p/blob/95f7c95fb387914b7860115add7082e76e9a03a1/coordination/reports/20261216-0422_codex_m003j-watchdog.md) registra os ensaios do comando com 4.14.0 na bancada. O script não depende desse projeto.
