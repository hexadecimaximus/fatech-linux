# Empacotamento de software Debian com Docker

## Manual de estudo e referência prática

__Baseado nas video aulas de Eriberto Mota sobre empacotamento Debian com Docker__,  
cujos links se encontram abaixo:  
`[Empacotamento Debian - Empacotamento com Docker (aula 1)](https://www.youtube.com/watch?v=xXpX4MGqrUs)`  
`[Empacotamento Debian - Empacotamento com Docker (aula 2) ](https://www.youtube.com/watch?v=HQJD7BogT9s)`  

---

## Sumário

1. Introdução  
2. Fundamentos do Docker  
   - 2.1. O que é Docker  
   - 2.2. Imagens e containers  
   - 2.3. Imagens oficiais e de terceiros  
   - 2.4. Tags e versões  
3. Operações fundamentais com Docker  
   - 3.1. Obtenção de imagens  
   - 3.2. Criação e execução de containers  
   - 3.3. Administração dos containers  
   - 3.4. Persistência e armazenamento de imagens  
4. Construção de imagens Debian com debootstrap  
   - 4.1. Preparação do sistema básico  
   - 4.2. Importação do sistema para o Docker  
   - 4.3. Criação de uma imagem de empacotamento  
5. Organização dos ambientes de trabalho  
   - 5.1. Imagem-base  
   - 5.2. Imagem de empacotamento  
   - 5.3. Containers independentes  
   - 5.4. Atualização das imagens  
6. Preparação do código-fonte upstream  
   - 6.1. Obtenção do código-fonte upstream  
   - 6.2. Preparação do diretório Debian  
   - 6.3. Changelog e metadados  
7. Construção e validação de pacotes  
   - 7.1. Dependências de construção  
   - 7.2. Construção com debuild  
   - 7.3. Conferência do pacote  
8. Testes em ambientes limpos  
   - 8.1. Instalação do pacote  
   - 8.2. Remoção do pacote  
   - 8.3. Limitações com aplicações gráficas  
9. Segurança e boas práticas  
10. Fluxo de trabalho completo  
11. Referência rápida de comandos  
12. Considerações finais  

---

# 1. Introdução

O empacotamento  de  software  para  Debian  envolve  mais  do que compilar um   
programa e produzir um arquivo `.deb`.  

É  necessário  preparar  um  ambiente de construção, instalar as ferramentas e   
dependências  apropriadas,  organizar os arquivos de empacotamento, produzir o   
pacote e verificar se ele funciona corretamente.  

Um problema recorrente nesse processo é a contaminação do ambiente de construção.  

Ao longo do trabalho, ferramentas, bibliotecas e outros pacotes são instalados   
no sistema. Com o tempo, o ambiente pode acumular dependências que não deveriam   
ser necessárias para a construção do software.  

Isso  pode produzir  uma  situação  enganosa: o pacote é construído e funciona   
naquele ambiente, mas apresenta problemas quando outra pessoa tenta reproduzir   
a construção ou instalar o resultado em um sistema limpo.  

Uma maneira de reduzir esse problema é utilizar ambientes isolados.  

Nas aulas que servem de base para este manual, Eriberto apresenta duas abordagens:  

- Utilização de jaulas tradicionais para empacotamento.  
- Utilização de containers Docker.  

A vantagem destacada para o Docker é a  possibilidade de iniciar um ambiente a   
partir  de  uma  imagem  previamente  preparada,  preservando uma base limpa e   
permitindo a execução de diferentes tarefas em paralelo.  

A proposta  deste  manual  é  apresentar  esse  fluxo  de  trabalho de maneira   
organizada,  permitindo  compreender  tanto  os  comandos  quanto  a  razão de   
utilizá-los.  

## 1.1. Objetivos

Ao final do estudo, espera-se compreender como:  

- Utilizar imagens Debian no Docker.  
- Criar containers independentes para tarefas de empacotamento.  
- Construir imagens Debian com `debootstrap`.  
- Preparar ambientes com ferramentas de empacotamento.  
- Obter código-fonte de projetos upstream.
- Preparar os arquivos de empacotamento Debian.
- Construir pacotes binários com `debuild`.
- Verificar os pacotes com ferramentas locais.
- Instalar e testar os pacotes em containers limpos.  

## 1.2. Escopo

Este manual acompanha os procedimentos apresentados nas aulas.  

As demonstrações originais utilizam versões e configurações disponíveis em 2019.  
Nomes  de  imagens,  versões  Debian,  pacotes,  repositórios   e  detalhes de   
infraestrutura podem ter mudado.  

Por  isso, os exemplos devem ser interpretados como modelos de procedimento, e   
não como uma receita universal para qualquer versão do Debian.  

---

# 2. Fundamentos do Docker

## 2.1. O que é Docker

Docker  é  uma  tecnologia  de  containers  que permite executar aplicações em   
ambientes  isolados,  utilizando  recursos  do  kernel  do sistema operacional   
hospedeiro.

Um container não equivale a uma máquina virtual convencional.  

Uma máquina virtual normalmente utiliza um hipervisor para virtualizar recursos  
de hardware e executar um sistema operacional convidado.  

O Docker trabalha em outro nível: os containers compartilham o kernel do sistema   
hospedeiro e utilizam mecanismos de isolamento do sistema operacional.  

De maneira simplificada:  

- A máquina virtual possui seu próprio sistema operacional convidado (ou guest)  
e kernel.  
- O container possui um ambiente de execução isolado, mas compartilha o kernel   
do hospedeiro (ou host).  

Essa  característica  torna  os containers mais leves do que máquinas virtuais   
completas em muitos cenários.  

No contexto do  empacotamento  Debian,  o container pode ser entendido como um   
ambiente isolado no qual se executam as ferramentas necessárias para construir   
e testar pacotes.  

## 2.2. Imagens e containers

Dois conceitos são fundamentais no Docker: imagens e containers.  

### Imagem

Uma  imagem  representa  um  ambiente  utilizado  como  base para a criação de   
containers.  

Pode conter:  

- Um sistema de arquivos.  
- Bibliotecas.  
- Aplicações.  
- Ferramentas de administração.  
- Configurações necessárias para determinada finalidade.  

Uma imagem Debian, por exemplo, pode fornecer um ambiente mínimo de uma versão   
específica do sistema.  

### Container

Um container é uma instância criada a partir de uma imagem.  

Quando  um  container  é  iniciado,  suas alterações são armazenadas na camada   
gravável associada àquela instância.  

Isso significa que modificar um container não modifica automaticamente a imagem   
original.  

Considere o seguinte exemplo:  

1. Existe uma imagem Debian.  
2. Um container é criado a partir dela.  
3. O administrador instala `nano` dentro desse container.  
4. Outro container é criado a partir da mesma imagem original.  

O segundo container não recebe automaticamente o `nano` instalado no primeiro.  

Essa  independência  é  uma  das  características  mais úteis do Docker para o   
empacotamento.  

É possível manter uma imagem-base intacta e criar diversos ambientes de trabalho  
à partir dela.  

## 2.3. Imagens oficiais e de terceiros

O  Docker  Hub  disponibiliza  imagens  mantidas por diferentes organizações e   
usuários.  

Entretanto, nem todas as imagens possuem o mesmo nível de confiabilidade.  

Uma  imagem  de  terceiros  pode conter configurações, programas ou alterações   
desconhecidas.  

Por esse motivo, deve-se avaliar a procedência das imagens utilizadas.  

Sempre que possível, prefira imagens oficiais ou imagens construídas e mantidas   
pelo próprio responsável pelo projeto.  

No  caso  do  Debian, a imagem oficial é uma opção para iniciar um ambiente de   
trabalho.  

A procedência, a documentação, as tags disponíveis e o processo de atualização   
devem ser verificados antes de utilizar uma imagem em atividades importantes.  

## 2.4. Tags e versões

Uma imagem pode possuir diferentes tags.  

A tag identifica uma variante ou versão disponibilizada pelo mantenedor.  

Por exemplo:  

```bash
debian:stable
debian:testing
debian:12
debian:13
```

Os nomes acima são exemplos de identificação. A disponibilidade e o significado   
das tags dependem do repositório e do momento em que são consultados.  

Uma tag como `stable` pode apontar para uma versão diferente após uma atualização   
do Debian.  

Para obter maior previsibilidade, prefira  identificar explicitamente a versão   
desejada e registrar qual imagem foi utilizada.  

Isso é especialmente  importante  quando se pretende reproduzir uma construção   
posteriormente.  

---

# 3. Operações fundamentais com Docker

Os  comandos  apresentados  nesta  seção  correspondem  às  operações  básicas   
demonstradas nas aulas.  

## 3.1. Obtenção de imagens

Para obter uma imagem de um repositório:  

```bash
docker pull debian
```

Esse comando solicita a imagem Debian disponibilizada no repositório padrão.  

Para solicitar uma tag específica:  

```bash
docker pull debian:13
```

A imagem baixada poderá ser utilizada na criação de containers.  

### Listagem das imagens

Para listar as imagens disponíveis localmente:  

```bash
docker image ls
```

Também é possível utilizar:  

```bash
docker images
```

A listagem apresenta informações como:  

- Repositório.  
- Tag.  
- Identificador da imagem.  
- Data de criação.  
- Tamanho.  

### Inspeção de uma imagem

Para consultar os metadados de uma imagem:  

```bash
docker image inspect debian:13
```

A inspeção pode ajudar a identificar configurações e características da imagem.  

## 3.2. Criação e execução de containers

O comando fundamental para criar e iniciar um container é:  

```bash
docker run
```

Uma execução interativa pode ser realizada da seguinte maneira:  

```bash
docker run -it debian:13 /bin/bash
```

Os parâmetros possuem os seguintes significados:  

| Parâmetro   | Função                                  |  
|-------------|-----------------------------------------|  
| `-i`        | Mantém a entrada padrão aberta.         |  
| `-t`        | Cria um terminal virtual.               |  
| `/bin/bash` | Programa executado dentro do container. |  

Para atribuir um nome ao container:  

```bash
docker run -it --name debian-teste debian:13 /bin/bash
```

O nome facilita a administração posterior.  

### Remoção automática

Também é possível solicitar a remoção automática do container quando ele termina:  

```bash
docker run -it --rm debian:13 /bin/bash
```

Essa opção é útil para experimentos temporários.  

Entretanto, não deve ser utilizada quando se pretende preservar o container para   
continuar o trabalho posteriormente.  

## 3.3. Administração dos containers

Para listar os containers em execução:  

```bash
docker container ls
```

Para listar todos os containers, inclusive os parados:  

```bash
docker container ls -a
```

Também é possível utilizar as formas tradicionais:  

```bash
docker ps
docker ps -a
```

### Parar um container

```bash
docker stop debian-teste
```

### Iniciar novamente um container

```bash
docker start debian-teste
```

### Acessar um container em execução

```bash
docker exec -it debian-teste /bin/bash
```

O comando  `exec` permite executar um novo processo dentro de um container que   
já está em funcionamento.  

### Remover um container

Depois de parar o container:  

```bash
docker rm debian-teste
```

A  remoção  do  container  não  significa  necessariamente a remoção da imagem   
utilizada por ele.  

Essa distinção é importante para preservar imagens-base reutilizáveis.  

## 3.4. Persistência e armazenamento de imagens

As alterações realizadas em um container não são automaticamente incorporadas à   
imagem original.  

Quando  se  deseja  preservar  o  estado de um container como uma nova imagem,   
pode-se utilizar:  

```bash
docker commit debian-teste debian-empacotamento:teste
```

O comando cria uma nova imagem a partir das alterações presentes no container.  

Esse  procedimento  aparece  nas aulas  como uma maneira prática de preparar e   
atualizar imagens de trabalho.  

Entretanto, `docker commit` não substitui a documentação das etapas de construção.   
Para um  ambiente que precise ser reproduzido por outras pessoas, é preferível   
registrar a preparação em um Dockerfile ou em scripts versionados.  

### Exportação e importação de imagens

O Docker possui operações diferentes para exportar imagens e sistemas de arquivos   
de containers.  

#### docker save e docker load

Para salvar uma imagem:

```bash
docker save -o debian-empacotamento.tar debian-empacotamento:teste
```

Para restaurá-la:

```bash
docker load -i debian-empacotamento.tar
```

`docker save` preserva a estrutura da imagem, incluindo suas camadas e metadados.  

#### docker export e docker import

Para exportar o sistema de arquivos de um container:

```bash
docker export -o container.tar debian-teste
```

Para importar o arquivo e criar uma nova imagem:

```bash
docker import container.tar debian-importado:teste
```

A diferença é importante:

- `save` e `load` trabalham com imagens Docker.  
- `export` e `import` trabalham com o sistema de arquivos de um container e não   
preservam a estrutura original de camadas e metadados da imagem.  

Não se deve tratar esses dois conjuntos de comandos como equivalentes.  

---

# 4. Construção de imagens Debian com debootstrap

Nas aulas, o palestrante apresenta uma alternativa às imagens prontas do Docker:   
construir uma imagem Debian utilizando `debootstrap`.  

Essa  abordagem  permite  preparar um sistema básico a partir dos repositórios   
Debian.  

## 4.1. Preparação do sistema básico

`debootstrap` é uma ferramenta utilizada para instalar um sistema Debian mínimo   
em um diretório.  

De maneira geral, sua sintaxe é:  

```bash
debootstrap SUITE DIRETORIO MIRROR
```

Exemplo ilustrativo:  

```bash
sudo debootstrap trixie ./rootfs \
    http://deb.debian.org/debian
```

Nesse exemplo:  

- `trixie` identifica a versão Debian desejada.  
- `./rootfs` é o diretório que receberá o sistema.  
- O último argumento identifica o repositório utilizado.  

A versão e o nome da suíte devem ser ajustados conforme a finalidade do ambiente.  

Ao terminar, o diretório conterá a estrutura básica do Debian.  

## 4.2. Importação do sistema para o Docker

O sistema de arquivos criado pelo `debootstrap` pode ser empacotado em um arquivo  
 tar e importado para o Docker.  

Um fluxo ilustrativo é:  

```bash
sudo tar -C ./rootfs -c . | \
    docker import - debian-base:trixie
```

A operação cria uma imagem Docker a partir do sistema de arquivos.  

É importante compreender que `docker import` não preserva automaticamente todas   
as configurações de uma imagem construída por meio de um Dockerfile.  

Após a  importação,  deve-se  verificar  o conteúdo e definir as configurações   
necessárias para iniciar o container.  

Por exemplo:  

```bash
docker image inspect debian-base:trixie
```

A execução de um container pode ser testada com:  

```bash
docker run -it debian-base:trixie /bin/bash
```

Caso a  imagem  não  possua um comando padrão adequado, o programa de execução   
deverá ser informado explicitamente.  

## 4.3. Preparação do ambiente interno

Depois de iniciar o container, o ambiente Debian poderá ser atualizado:  

```bash
apt-get update
apt-get upgrade
```

A primeira operação atualiza as informações sobre os pacotes disponíveis.  

A segunda  instala as  atualizações  disponíveis  para os pacotes presentes no   
sistema.  

A instalação das ferramentas de empacotamento pode ser feita posteriormente.  

É necessário lembrar que um sistema criado por `debootstrap` é mínimo. Ele pode   
não possuir  listas de  pacotes  atualizadas,  ferramentas  administrativas ou   
dependências necessárias para a atividade.  

A preparação deve ser feita de acordo com o trabalho que será executado.  

---

# 5. Organização dos ambientes de trabalho

Uma das  ideias centrais das aulas é manter imagens separadas para finalidades   
diferentes.  

O  objetivo  é  evitar  que o  ambiente  utilizado para construir pacotes seja  
confundido com a instalação básica do Debian.  

## 5.1. Imagem-base

A imagem-base deve conter um sistema Debian mínimo.  

Ela funciona como ponto de partida para os demais ambientes.  

Uma organização possível é:  

```text
Imagens Docker
|
+-- debian-base
|
+-- debian-empacotamento
|
+-- debian-testes
```

A imagem-base deve ser preservada sempre que possível.  

Ela representa o ambiente inicial, sem as ferramentas e modificações específicas   
das tarefas de empacotamento.  

## 5.2. Imagem de empacotamento

A  partir  da  imagem-base,  cria-se  um  container destinado à instalação das   
ferramentas necessárias.  

Nas videoaulas, são mencionados pacotes como:  

- `devscripts`
- `debhelper`
- `gnupg`

Essas ferramentas atendem a diferentes etapas do processo de empacotamento.  

Uma instalação inicial pode ser feita com:  

```bash
apt-get update
apt-get install devscripts debhelper gnupg
```

A relação acima é ilustrativa, não uma lista completa para todos os projetos.  

As  dependências  adicionais devem ser determinadas conforme o pacote que será   
construído.  

Depois da preparação, pode-se criar uma nova imagem:

```bash
docker commit container-empacotamento \
    debian-empacotamento:trabalho
```

Essa imagem poderá ser reutilizada para iniciar novos containers.  

## 5.3. Containers independentes

A partir de uma mesma imagem, podem ser criados vários containers.  

Por exemplo:  

```bash
docker run -it --name pacote-a \
    debian-empacotamento:trabalho /bin/bash
```

Em outro terminal:  

```bash
docker run -it --name pacote-b \
    debian-empacotamento:trabalho /bin/bash
```

Os dois containers utilizam a mesma imagem, mas possuem estados independentes.  

Isso  permite  trabalhar simultaneamente em pacotes diferentes sem misturar os   
ambientes.  

A vantagem é particularmente interessante quando se trabalha com várias versões   
Debian ou com diferentes tarefas de empacotamento.  

## 5.4. Atualização das imagens

As imagens utilizadas no trabalho precisam receber atualizações.  

Dentro do container:  

```bash
apt-get update
apt-get upgrade
```

Depois de atualizar o ambiente, pode-se remover os arquivos de pacotes baixados:  

```bash
apt-get clean
```

A operação libera espaço ocupado pelo cache local do APT.  

Se o estado atualizado precisar ser preservado como imagem:  

```bash
docker commit container-empacotamento \
    debian-empacotamento:atualizado
```

É recomendável  identificar  as  imagens  com tags que permitam reconhecer sua   
finalidade e data de preparação.  

Por exemplo:  

```text
debian-empacotamento:trixie-2026-12
```

O uso de tags identificáveis facilita a manutenção e a recuperação de ambientes   
anteriores.  

---

# 6. Preparação do código-fonte Debian

A construção de um pacote começa antes da execução do compilador.  

É  necessário  obter  o  código-fonte  correto  e  compreender  os arquivos de   
empacotamento Debian associados a ele.  

## 6.1. Obtenção do código-fonte

O comando utilizado nas aulas é:  

```bash
apt-get source NOME_DO_PACOTE
```

Exemplo:

```bash
apt-get source stress
```

Esse comando obtém o pacote-fonte correspondente à configuração dos repositórios   
APT.  

Para que funcione, os repositórios de código-fonte precisam estar habilitados.  

Em  sistemas  Debian,  isso  envolve  a  configuração  apropriada das entradas   
`deb-src`.  

Depois de modificar a configuração dos repositórios:  

```bash
apt-get update
```

O comando atualiza as informações necessárias para localizar os pacotes-fonte.  

A  obtenção do código-fonte não deve ser confundida com a instalação do pacote   
binário.  

O pacote-fonte  contém os arquivos necessários para a construção, incluindo os   
metadados de empacotamento Debian.  

## 6.2. Estrutura de empacotamento Debian

Um pacote-fonte Debian normalmente contém um diretório chamado `debian`.  

Esse diretório  reúne os  arquivos  que descrevem como o código-fonte deve ser   
transformado em pacotes Debian.  

Entre os arquivos importantes estão:  

| Arquivo            | Finalidade                                                      |  
|--------------------|-----------------------------------------------------------------|  
| `debian/control`   | Descreve os pacotes-fonte e binários, dependências e metadados. |  
| `debian/changelog` | Registra versões, alterações e informações de manutenção.       |  
| `debian/rules`     | Define as regras de construção.                                 |  
| `debian/copyright` | Registra informações de direitos autorais e licenciamento.      |  
| `debian/watch`     | Pode descrever como verificar novas versões upstream.           |  
| `debian/patches/`  | Pode conter patches aplicados ao código-fonte.                  |  

A estrutura exata varia conforme o pacote e o formato de empacotamento utilizado.  

O  diretório  `debian` é essencial para compreender como o projeto é preparado   
para o ecossistema Debian.  

## 6.3. Changelog e histórico

O arquivo `debian/changelog` é um dos primeiros arquivos que devem ser examinados.  

Ele registra as versões do pacote e as alterações realizadas pelos mantenedores.  

Para visualizar seu conteúdo:  

```bash
cat debian/changelog
```

Também é possível utilizar:  

```bash
less debian/changelog
```

Antes de modificar um pacote, é importante verificar:  

- Qual é a versão atual.  
- Qual versão será construída.  
- Quem é o mantenedor.  
- Quais alterações já foram realizadas.  
- Se existem correções ou modificações pendentes.  

O changelog  não é apenas um arquivo informativo: ele participa diretamente da   
identificação da versão do pacote.  

## 6.4. Git e Git-Buildpackage

As  aulas  demonstram  a  utilização  de Git e Git-Buildpackage no processo de   
manutenção dos pacotes.  

Git  permite controlar as alterações realizadas no código-fonte e nos arquivos   
de empacotamento.  

Git-Buildpackage,  normalmente abreviado como  `gbp`, oferece ferramentas para   
trabalhar com pacotes Debian mantidos em repositórios Git.  

Entre as operações demonstradas está a criação de tags:  

```bash
gbp tag
```

A operação está relacionada à identificação de uma versão do pacote no histórico   
Git.  

O  procedimento  exato  depende  da  configuração do repositório e do fluxo de   
trabalho adotado pelo mantenedor.  

Antes de  executar  comandos que criam tags ou enviam alterações, é necessário   
conferir o estado do repositório.  

Comandos úteis:  

```bash
git status
git log --oneline
git tag
```

Essas  operações ajudam a verificar o histórico e identificar alterações ainda   
não registradas.  

---

# 7. Construção de pacotes

## 7.1. Preparação das dependências

Antes de construir um pacote, é necessário instalar as ferramentas e dependências   
exigidas pelo projeto.  

As dependências de construção são declaradas no arquivo:  

```text
debian/control
```

Entre os campos relevantes estão:  

```text
Build-Depends
Build-Depends-Indep
```

O  conjunto de dependências pode variar conforme a arquitetura e a natureza do   
pacote.  

A instalação  das ferramentas gerais de empacotamento não garante que todas as   
dependências específicas estejam disponíveis.  

Por isso, deve-se examinar o arquivo `debian/control` e verificar se o ambiente   
está preparado.  

## 7.2. Construção com debuild

Nas aulas, o comando `debuild` é utilizado para construir pacotes.  

Uma execução comum é:  

```bash
debuild
```

O comando realiza as etapas de construção de acordo com a configuração do pacote.  

A opção `-S` é utilizada para construir somente o pacote-fonte:  

```bash
debuild -S
```

Esse procedimento é especialmente relevante no fluxo demonstrado pelo palestrante,   
no qual os pacotes-fonte são enviados ao Salsa para que a infraestrutura realize   
a construção dos binários e os testes.  

A opção `-S` não deve ser confundida com a construção de um pacote binário.  

## 7.3. Pacotes-fonte

Um pacote-fonte Debian reúne os arquivos necessários para reconstruir os pacotes   
binários.  

Entre os arquivos produzidos podem estar:  

- `.dsc`
- `.orig.tar.*`
- `.debian.tar.*`

Os nomes e a  quantidade  de arquivos dependem do formato do pacote-fonte e da   
organização do projeto.  

A geração de um  pacote-fonte permite distribuir o trabalho de construção para   
outra infraestrutura.  

No  fluxo  apresentado  nas  aulas, o  Salsa recebe o pacote-fonte e executa a   
construção dos binários.  

## 7.4. Assinatura e conferência

Antes  de  enviar  um pacote, é importante conferir o changelog, a versão e as   
informações de manutenção.  

O processo de empacotamento Debian também envolve assinaturas digitais.  

As assinaturas permitem verificar a autenticidade e a integridade dos arquivos  
assinados. 

O palestrante demonstra a  conferência dos arquivos e das assinaturas antes do  
envio. 

Não se deve enviar um pacote sem verificar se:  

- A versão está correta.  
- O changelog contém as alterações esperadas.  
- O mantenedor está identificado corretamente.  
- As modificações no código-fonte estão completas.  
- Os arquivos gerados correspondem à versão pretendida.  

A assinatura deve ser feita com uma chave apropriada e sob responsabilidade do   
mantenedor.  

---

# 8. Backports

Um  backport consiste em disponibilizar uma versão mais recente de um software   
em uma versão anterior do Debian.  

Isso permite oferecer correções ou funcionalidades mais recentes sem exigir que   
o usuário migre todo o sistema para uma versão mais nova.  

Nas  aulas,  o  palestrante  demonstra  a  preparação de um backport do pacote   
`schroot`.  

O  procedimento  envolve  obter  o  código-fonte  de uma versão mais recente e   
preparar sua construção para uma versão anterior do Debian.  

## 8.1. Escolha do código-fonte

O palestrante explica que prefere obter o código-fonte diretamente da versão de   
desenvolvimento  utilizada  por  ele, em vez de seguir necessariamente o fluxo   
tradicional de obter o pacote a partir do repositório de backports.  

Essa  é  uma  escolha  de fluxo de trabalho apresentada na aula, não uma regra   
obrigatória para todos os backports.  

O  método  adotado  deve  considerar  a  versão de origem, as dependências, as   
alterações necessárias e as políticas de manutenção do pacote.  

## 8.2. Preparação das dependências

Depois  de  obter  o  código-fonte,  é  necessário instalar as dependências de   
construção.  

O procedimento pode envolver:  

```bash
apt-get build-dep NOME_DO_PACOTE
```

Esse comando instala as dependências de construção declaradas para o pacote, de   
acordo com a configuração dos repositórios.  

Também podem ser necessárias dependências adicionais ou versões específicas de   
bibliotecas.  

O ambiente deve ser preparado para a versão Debian de destino.  

## 8.3. Construção do backport

A  construção  segue  o  fluxo normal de empacotamento, mas deve considerar as   
particularidades da versão de destino.  

Podem ser necessárias alterações no changelog e nos arquivos de empacotamento.  

Depois das modificações, o pacote pode ser construído com:  

```bash
debuild
```

A construção deve ser verificada antes de disponibilizar o pacote.  

O  objetivo não é simplesmente produzir um arquivo `.deb`, mas assegurar que o   
software possa ser instalado e utilizado na versão Debian pretendida.  

---

# 9. Integração com Salsa

O  Salsa  é  a  plataforma  Git  utilizada  pelo  projeto Debian para hospedar   
repositórios e colaborar no desenvolvimento e manutenção de pacotes.  

Nas  aulas,  o  palestrante  utiliza o Salsa como parte do processo de envio e   
validação dos pacotes.  

## 9.1. Envio do código-fonte

Depois de preparar o pacote-fonte e  conferir as alterações, o mantenedor pode   
enviá-lo ao ambiente de colaboração.  

O fluxo demonstrado utiliza Git e tags.  

Exemplos de operações:  

```bash
git status
git log --oneline
git push
git push --tags
```

O envio das tags é importante quando elas fazem parte do fluxo de manutenção do   
pacote.  

O endereço remoto e a configuração de autenticação devem ser definidos conforme   
o repositório utilizado.  

## 9.2. Construção e testes automatizados

Nas aulas, o envio ao Salsa desencadeia uma sequência de atividades automatizadas.  

O palestrante demonstra uma infraestrutura que executa a construção do pacote e   
testes de validação.  

Entre as verificações mencionadas estão:  

- Construção do pacote.  
- `reprotest`.  
- `lintian`.  
- Outros testes associados ao pipeline do projeto.  

### reprotest

O  `reprotest`  verifica  se uma construção pode ser reproduzida sob condições   
diferentes.  

A ideia é identificar se o resultado  depende indevidamente de características   
específicas do ambiente de construção.  

### lintian

O  `lintian`  analisa  pacotes Debian em busca de problemas, inconsistências e   
possíveis violações das políticas de empacotamento.  

Ele  ajuda  a identificar problemas que podem passar despercebidos durante uma   
construção aparentemente bem-sucedida.  

### Resultado do pipeline

O resultado dos testes permite verificar se o pacote foi construído e se passou   
pelas verificações configuradas.  

O palestrante demonstra a consulta aos resultados do pipeline antes de considerar   
o trabalho concluído.  

É importante observar que os testes executados dependem da configuração atual do   
projeto e da infraestrutura utilizada.  

A lista apresentada nas aulas representa o ambiente demonstrado em 2019, e não   
uma  garantia  de  que  todos  os projetos Salsa executem exatamente as mesmas   
verificações.  

---

# 10. Testes em ambientes limpos

Um dos pontos mais importantes das aulas é a verificação do pacote em um ambiente  
limpo.  

Um pacote pode funcionar no ambiente em que foi construído porque esse ambiente   
já possui bibliotecas, ferramentas e dependências adicionais.  

Isso pode esconder problemas.  

Para reduzir esse risco, o palestrante  demonstra a instalação do pacote em um   
container criado a partir de uma imagem-base limpa.  

## 10.1. Instalação do pacote

Primeiro, o  pacote construído precisa ser disponibilizado dentro do container   
de testes.  

O Docker oferece o comando `docker cp` para copiar arquivos entre o hospedeiro   
e um container.  

Exemplo:  

```bash
docker cp pacote.deb container-testes:/tmp/
```

Depois, dentro do container:  

```bash
apt-get update
apt-get install /tmp/pacote.deb
```

A instalação permite verificar se o pacote pode ser instalado e se as dependências   
necessárias são resolvidas corretamente.  

Esse  procedimento  ajuda a  detectar  dependências que estavam disponíveis no   
ambiente de construção, mas não foram declaradas corretamente.  

## 10.2. Autopkgtest

O  `autopkgtest`  é  utilizado para executar testes automatizados associados a   
pacotes Debian.  

Nas aulas, o palestrante utiliza o teste em um ambiente limpo para verificar se   
o pacote  funciona  sem  depender  indevidamente das ferramentas instaladas na   
jaula de empacotamento.  

O  objetivo  é  verificar o  comportamento do pacote depois de instalado em um   
sistema que não possui todo o ambiente de construção.  

A  ferramenta pode ser executada conforme a configuração de testes do pacote e   
do ambiente utilizado.  

Um exemplo de comando:  

```bash
autopkgtest
```

Esse  exemplo  não  representa  uma invocação completa para qualquer pacote. O   
comando  normalmente  precisa  receber  os  parâmetros adequados ao pacote, ao   
ambiente e ao executor de testes.  

A  documentação do pacote e da ferramenta deve ser consultada antes de definir   
a execução.  

## 10.3. Limitações com aplicações gráficas

O palestrante observa que alguns testes relacionados a aplicações gráficas podem   
apresentar mensagens de erro quando executados dentro de containers.  

Um exemplo é a ausência de um servidor gráfico ou de um display disponível.  

Isso não significa automaticamente que o pacote esteja quebrado.  

É necessário distinguir:  

- Falha real do software.  
- Falta de infraestrutura gráfica no ambiente de teste.  
- Teste que depende de recursos não disponibilizados pelo container.  

A  ausência  de uma  interface gráfica pode impedir a execução de determinados   
testes, mesmo quando o pacote foi instalado corretamente.  

O ambiente de teste precisa oferecer os recursos exigidos pelo programa.  

### Observação sobre pbuilder e cowbuilder

A  aula  também  menciona uma dificuldade envolvendo `cowbuilder` e a execução   
dentro do Docker.  

O  palestrante  demonstra  uma alternativa baseada na exportação do sistema de   
arquivos para realizar determinadas operações fora do container.  

Essa  limitação  deve ser  entendida  no  contexto da versão e da configuração   
utilizadas na gravação.  

Não se deve  concluir  que  `pbuilder` ou  `cowbuilder`  sejam  universalmente   
incompatíveis com Docker. O comportamento depende da configuração do ambiente,   
dos recursos disponíveis e da versão das ferramentas.  

---

# 11. Segurança e boas práticas

O uso de containers não elimina a necessidade de cuidados de segurança.  

Um  container  fornece  isolamento,  mas  não  equivale  a uma máquina virtual   
completamente independente.  

## 11.1. Cuidado com imagens de terceiros

Utilize imagens de procedência conhecida.  

Sempre que possível:  

- Prefira imagens oficiais.  
- Examine as tags disponíveis.  
- Evite imagens abandonadas.  
- Registre a origem da imagem.  
- Atualize os ambientes periodicamente.  

## 9.2. Evite o uso indiscriminado de --privileged

O parâmetro:  

```bash
--privileged
```

concede  ao  container  permissões  adicionais e amplia significativamente seu   
acesso aos recursos do hospedeiro.  

Ele não deve ser utilizado como padrão.  

Se  uma  tarefa  exigir  acesso especial a dispositivos ou recursos do kernel,   
deve-se avaliar primeiro se é possível conceder somente as permissões necessárias.  

O  isolamento  é uma das razões para utilizar containers. Conceder privilégios   
excessivos reduz os benefícios dessa separação.  

## 9.3. Preserve as imagens-base

Uma  imagem-base  deve  ser  tratada  como  referência para a criação de novos   
ambientes.  

Evite utilizar diretamente a imagem-base para todas as atividades.  

Uma organização mais controlada mantém:  

- Uma imagem mínima do Debian.  
- Uma imagem com ferramentas de empacotamento.  
- Containers temporários ou independentes para cada tarefa.  
- Um ambiente separado para testes de instalação.  

## 9.4. Registre as modificações

O  uso  de  `docker commit` é conveniente, mas pode dificultar a reprodução do   
ambiente quando as modificações não são documentadas.  

Registre:  

- Versão Debian utilizada.  
- Data de preparação.  
- Pacotes instalados.  
- Configurações modificadas.  
- Origem da imagem.  
- Identificação da imagem resultante.  

Quando  o  ambiente  precisar  ser  reproduzido  por outras pessoas, considere   
utilizar Dockerfiles e scripts versionados.  

## 9.5. Não confunda isolamento com validação

Um  container  limpo  ajuda a identificar dependências ausentes e problemas de   
instalação.  

Entretanto, a utilização de containers não garante, por si só:  

- Segurança do pacote.  
- Ausência de vulnerabilidades.  
- Compatibilidade com todas as arquiteturas.  
- Reprodutibilidade completa.  
- Conformidade com todas as políticas Debian.  

Cada aspecto exige verificações próprias.  

---

# 12. Fluxo de trabalho completo

Esta seção reúne os procedimentos apresentados nas aulas em uma sequência única.  

## Etapa 1 — Preparar a imagem-base

Obter  uma  imagem  Debian  apropriada  ou  construir  um  sistema  mínimo com   
`debootstrap`.  

Verificar a versão e a procedência.  

## Etapa 2 — Criar o ambiente de empacotamento

Iniciar um container a partir da imagem-base.  

Atualizar os índices do APT:

```bash
apt-get update
```

Instalar as ferramentas necessárias:

```bash
apt-get install devscripts debhelper gnupg
```

Instalar também as dependências específicas do pacote.

## Etapa 3 — Preservar a imagem preparada

Criar uma imagem a partir do ambiente preparado:

```bash
docker commit container-empacotamento \
    debian-empacotamento:trabalho
```

## Etapa 4 — Criar um container para o pacote

```bash
docker run -it --name pacote-trabalho \
    debian-empacotamento:trabalho /bin/bash
```

O container será utilizado para a tarefa específica.

## Etapa 5 — Obter o código-fonte

Habilitar os repositórios de código-fonte e atualizar as informações do APT.

Depois:

```bash
apt-get source NOME_DO_PACOTE
```

## Etapa 6 — Examinar os arquivos Debian

Verificar os arquivos:

```text
debian/control
debian/changelog
debian/rules
debian/copyright
```

Examinar também os patches e demais arquivos presentes no diretório `debian`.

## Etapa 7 — Preparar as dependências

Instalar as dependências de construção e os programas necessários.

Verificar se o ambiente corresponde à versão Debian desejada.

## Etapa 8 — Construir o pacote

Para construir o pacote:

```bash
debuild
```

Para construir somente o pacote-fonte:

```bash
debuild -S
```

## Etapa 9 — Conferir o resultado

Verificar os arquivos produzidos, a versão, o changelog e as assinaturas.

Não enviar o resultado sem conferir se ele corresponde às alterações pretendidas.

## Etapa 10 — Enviar ao Salsa

Quando o fluxo do projeto utilizar o Salsa, enviar as alterações e as tags necessárias.

Acompanhar o pipeline de construção e os testes automatizados.

## Etapa 11 — Testar em um ambiente limpo

Criar um container a partir da imagem-base.

Copiar o pacote para o ambiente:

```bash
docker cp pacote.deb container-testes:/tmp/
```

Instalar:

```bash
apt-get update
apt-get install /tmp/pacote.deb
```

Executar os testes aplicáveis, incluindo `autopkgtest` quando configurado.

## Etapa 12 — Registrar o resultado

Documentar:

- Versão do pacote.
- Versão Debian utilizada.
- Resultado da construção.
- Resultado dos testes.
- Problemas encontrados.
- Alterações necessárias.

---

# 13. Referência rápida de comandos

## Docker

| Comando | Finalidade |
|---|---|
| `docker pull` | Baixar uma imagem. |
| `docker image ls` | Listar imagens locais. |
| `docker image inspect` | Consultar informações de uma imagem. |
| `docker run` | Criar e iniciar um container. |
| `docker ps` | Listar containers em execução. |
| `docker ps -a` | Listar todos os containers. |
| `docker exec` | Executar um processo em um container ativo. |
| `docker stop` | Parar um container. |
| `docker start` | Iniciar um container existente. |
| `docker rm` | Remover um container. |
| `docker commit` | Criar uma imagem a partir de um container. |
| `docker save` | Exportar uma imagem. |
| `docker load` | Importar uma imagem exportada com `save`. |
| `docker export` | Exportar o sistema de arquivos de um container. |
| `docker import` | Criar uma imagem a partir de um arquivo exportado. |
| `docker cp` | Copiar arquivos entre hospedeiro e container. |

## Debian e empacotamento

| Comando | Finalidade |
|---|---|
| `debootstrap` | Criar um sistema Debian mínimo. |
| `apt-get update` | Atualizar os índices de pacotes. |
| `apt-get upgrade` | Atualizar pacotes instalados. |
| `apt-get install` | Instalar ferramentas, dependências ou um pacote `.deb` local. |
| `apt-get remove` | Remover um pacote instalado. |
| `apt-get clean` | Remover arquivos do cache de pacotes. |
| `dh_make` | Gerar uma estrutura inicial de empacotamento Debian. |
| `debuild` | Construir pacotes Debian. |
| `debuild -b -us -uc` | Construir pacotes binários sem assinar os arquivos de saída. |
| `lintian` | Analisar pacotes Debian. |
| `dpkg-deb --info` | Exibir metadados de um pacote `.deb`. |
| `dpkg-deb --contents` | Listar o conteúdo de um pacote `.deb`. |

---

# 12. Considerações finais

O uso do Docker no empacotamento Debian oferece uma maneira prática de organizar ambientes de construção e testes.

A principal vantagem demonstrada nas aulas é a possibilidade de partir de uma imagem conhecida e criar containers independentes para diferentes tarefas.

Isso reduz a necessidade de reconstruir manualmente uma jaula a cada atividade e permite manter ambientes separados para diferentes versões Debian ou diferentes pacotes.

O fluxo apresentado demonstra que o empacotamento não termina quando o arquivo `.deb` é produzido.

É necessário conferir os metadados, verificar as dependências, analisar o pacote com ferramentas locais e testar a instalação em um ambiente limpo.

A construção e os testes em containers separados ajudam a revelar dependências que poderiam passar despercebidas em uma máquina já preparada para o desenvolvimento.

Por fim, Docker deve ser entendido como uma ferramenta de apoio ao processo de empacotamento, e não como substituto das ferramentas e políticas próprias do Debian.

O conhecimento dos arquivos de empacotamento, das dependências, das ferramentas de construção e dos mecanismos de teste continua sendo indispensável.

---

## Nota sobre a origem e a atualização deste material

Este manual foi organizado a partir de duas aulas de Eriberto Mota Filho sobre empacotamento Debian com Docker, gravadas em 2019.

Os exemplos preservam a abordagem demonstrada nas aulas, mas não pretendem reproduzir integralmente cada comando executado durante as gravações.

As versões das ferramentas, os repositórios, as imagens e os serviços de integração podem ter mudado desde então.

Antes de utilizar os procedimentos em um ambiente de produção, consulte a documentação atual do Debian, do Docker e das ferramentas de empacotamento envolvidas.

