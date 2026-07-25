# Contém alterações realizadas no FaTech Linux
Base: Kubuntu 26.04 LTS

---

## Versão 1.0.0
### Softwares adicionados
+ apache2
+ cisco+packet+tracer
+ mariadb+client
+ mariadb+server
+ mysql+client
+ mysql+server
+ postgresql+18
+ sqlite3
+ openjdk+11+jdk
+ python3+flask
+ python3+django
+ python3+pip
+ jupyter+notebook
+ docker.io
+ lxc
+ virtualbox
+ nginx
+ php
+ vscode
+ curl

### Softwares removidos
Os seguintes componentes foram removidos por não fazerem parte dos objetivos acadêmicos 
do projeto:
- KMail (cliente de e-mail)
- KOrganizer (agenda e calendário)
- Akregator (leitor de feeds RSS)
- Kontact (suite de produtividade pessoal)
- KAddressBook (catálogo de endereços)
- Akonadi Server
- Akonadi Backend MySQL

Os seguintes programas foram removidos para reduzir o tamanho da imagem ISO e manter o 
foco acadêmico da distribuição:
- KMines
- KPatience (KPat)
- KMahjongg
- KSudoku
- Elisa (reprodutor de música)
- Dragon Player (reprodutor multimídia)

### Pacotes Snap
Os seguintes pacotes Snap foram removidos:
- Firefox (versão Snap)
- Firmware Updater
- Snapd Desktop Integration
- GTK Common Themes
- Bare
- Core22

### Sistema Snap
O suporte ao formato Snap foi removido:
- snapd

### Observações
- Nesta versão não foram realizadas alterações visuais no Calamares.
- Nesta versão não foram realizadas alterações no Plymouth.
- Menus mantidos conforme fornecidos pela distribuição-base.
