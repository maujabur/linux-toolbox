# Console multiagente • candidato para revisão

Dependências: Bash, tmux, flock, awk e utilitários básicos de Linux.
Executar bash tests/lab-real.sh em ambiente descartável com sockets Unix disponíveis. O teste exige tmux real, usa socket privado e encerra apenas o servidor de teste. Conferir também a persistência entre conexões SSH independentes.

Após revisão, instalar os dois executáveis de scripts/lab lado a lado em ~/.local/bin com modo 0700. Guardar em ~/.config/lab (ou XDG_CONFIG_HOME/lab) dois arquivos locais 0600. Em session escrever o nome simples da sessão na primeira linha e o caminho absoluto do clone na segunda. Copiar rules.example como rules. Cada linha contém tipo, classe e expressão regular estendida separados por barras verticais. Alternativas dentro da expressão são permitidas. Validar com lab-watch NOME --check.

O cliente lab deve chamar lab-session e anexar com tmux attach-session -E à mesma sessão exata. O console fica à esquerda e o monitor à direita. Usar lab-watch NOME separadamente para observação. O monitor mostra texto potencialmente sensível. Não registrar ou enviar a saída. As cores indicam correspondências textuais, sem inferir conclusão por inatividade.

Repetir lab para recuperar lacunas. Parar em conflitos e preservar panes personalizados. Antes de atualizar, comparar hashes e guardar cópias datadas dos destinos. Trocar arquivos por renomeação no mesmo diretório. Para reverter, suspender o acesso pelo cliente e restaurar primeiro o recuperador e depois o monitor e regras anteriores. Coordenar a parada do monitor separadamente. Preservar sessões e agentes.

Os cabeçalhos usam negrito e a cor de cada agente. O monitor reserva primeiro a quantidade original de linhas de conteúdo. A partir de 33 linhas de altura, exibe separadores na largura do pane. A partir de 36, deixa também uma linha vazia entre os blocos. Os atributos ANSI são restaurados ao fim do cabeçalho antes dos destaques do conteúdo.
