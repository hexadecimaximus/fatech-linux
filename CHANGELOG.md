# Changelog


## [1.0.0-rc.3] - 2026-12-13 - Em desenvolvimento - Rodrigo de Freitas <codname.hexadecimaximus@gmail.com>

### Adicionado
- Personalização da identidade visual do Calamares para o FaTech Linux através
do pacote fatech-calamares-settings.
- Configuração do Fish como shell padrão dos usuários criados pelo instalador.
- Tradução e personalização do lançador de instalação para o português brasileiro.
- Novos wallpapers da mascote Owl.
- Disponibilização da documentação do FaTech Linux na Área de Trabalho dos 
usuários.

## 2026-12-23 - Rodrigo de Freitas <codname.hexadecimaximus@gmail.com>
- Inclusão do Docker para execução de sistemas gerenciadores de bancos de dados 
em contêineres.
- Disponibilização de launchers individuais para inicialização dos contêineres 
e acesso interativo aos respectivos SGBDs.
- Inclusão de documentação sobre o uso do Docker e dos launchers de SGBDs, com 
orientações para utilização em ambientes acadêmicos e de laboratório.


### Alterado - 2026-12-23 - Rodrigo de Freitas <codname.hexadecimaximus@gmail.com>
- Migração do e-mail de assinatura/manutenção para `codname.hexadecimaximus@gmail.com`
  (registro anterior mantido no `rc-2` por fidelidade histórica).

### Alterado
- Atualização das configurações de branding do Calamares.
- Ajuste da política de senhas do instalador, permitindo senhas simples para 
ambientes acadêmicos e de laboratório.
- Ajustes no processo de instalação para remover componentes utilizados 
exclusivamente durante a sessão Live.
- Substituição do pacote calamares-settings-debian pelo pacote personalizado 
fatech-calamares-settings.

### Corrigido
- Arquivo de instalação duplicado na Área de Trabalho retirado.

## [1.0.0-rc-2] - 2026-12-12 - Rodrigo de Freitas <rodcesar.freitas@gmail.com>

### Adicionado
- Ícone de instalação do FaTech na área de trabalho da sessão live.
- Personalização do background do LightDM.
- Personalização do background do GRUB.
- Personalização da identificação do sistema como FaTech Linux.
- Inclusão de wallpapers próprios.

### Corrigido
- Persistência do shell Fish para usuários comuns após a instalação.
- Autenticação obrigatória na sessão live.
- Configuração do GRUB durante a instalação.
- Problemas relacionados à criação de usuários pelo Calamares.
- Remoção do usuário fatech durante a instalação do sistema.

### Alterado
- Atualização do script de construção.
- Conversão das imagens de background do GRUB para PNG.
- Ajustes no conjunto de pacotes padrão.

### Removido
- Aplicativos não utilizados no ambiente acadêmico.
- Plymouth desativado.
