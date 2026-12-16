# Padrões do codex-agente

Para o lançador que define `CODEX_HOME="$HOME/.config/codex-agente"` antes
de executar o Codex CLI. Requer Bash, GNU coreutils, Python 3.11+ (tomllib)
e um config.toml existente do próprio usuário. Execute sem sudo na raiz do toolbox.

    bash scripts/setup-codex-agente.sh --dry-run
    bash scripts/setup-codex-agente.sh --apply

O [fragmento TOML](../configs/codex-agente/defaults.toml) usa workspace-write,
rede habilitada, aprovação on-request e revisão pelo usuário. A rede fica
disponível para comandos dentro do sandbox sem uma pergunta por conexão.
Use em projetos confiáveis. A escrita continua limitada ao workspace e às
raízes permitidas. Solicitações de ampliação de acesso vão ao usuário.
Regras já aprovadas e restrições administrativas continuam valendo.

A simulação valida compatibilidade e exibe os padrões. A aplicação acrescenta
apenas chaves ausentes no início do TOML, preserva o texto existente e cria
backup datado antes da troca atômica. Repetir com os mesmos valores não grava
nada. Evite edições simultâneas. Se houver conflito ou perfil explícito,
compare manualmente as quatro chaves com o fragmento. Se já existir uma seção
[sandbox_workspace_write], use network_access dentro dela em vez da chave
pontuada na raiz. Não copie arquivos de credenciais para o repositório.

## Verificação e reversão

Abra uma nova sessão e confira as permissões em /status. Sessões retomadas,
opções da linha de comando, configurações do projeto e políticas gerenciadas
podem alterar os valores efetivos. Não é preciso reiniciar outros agentes.
Teste a resolução com `getent hosts github.com api.github.com` e consulte
`gh auth status`. Se o SSH falhar por propriedade de arquivos apenas dentro
do sandbox, compare uma leitura Git fora dele mediante aprovação antes de
alterar SSH, DNS ou credenciais.

Para reverter, compare o backup indicado pelo script com o arquivo atual e
remova somente as linhas acrescentadas. Se não houve outras edições, restaure
a cópia datada com cp -p. Confira em nova sessão.

Validado com Codex CLI 0.177.4 via config/read em processo isolado.
[Referência de configuração](https://developers.openai.com/codex/config-reference/).
