# Empacotamento de software Debian com Docker

## Manual de estudo e referência prática

__Baseado nas video aulas de Eriberto Mota sobre empacotamento Debian com Docker__,  
cujos links se encontram abaixo:  
[Empacotamento Debian - Empacotamento com Docker (aula 1)](https://www.youtube.com/watch?v=xXpX4MGqrUs)  
[Empacotamento Debian - Empacotamento com Docker (aula 2)](https://www.youtube.com/watch?v=HQJD7BogT9s)  
[Guia empacotamento versão Pocket](https://eriberto.pro.br/debian/guia_empacotamento_debian_3.6.pdf)

---

## Sumário

1. Introdução  
   - 1.1. Objetivos  
   - 1.2. Escopo  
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
   - 4.3. Preparação do ambiente interno  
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
13. Glossário
---

# 1. Introdução

> [!IMPORTANT]                                                                 
> __Aviso sobre o escopo deste manual__                                        
>                                                                              
> Este manual aborda a compilação e o empacotamento de programas relativamente simples, cujas dependências de construção e execução podem ser facilmente 
> identificadas e satisfeitas por meio dos repositórios Debian.                
>                                                                              
> Não são abordados projetos com cadeias complexas de dependências, bibliotecas externas que exijam compilação prévia, dependências circulares ou procedimentos especiais de 
> construção e empacotamento.                                                 
>                                                                              
> O objetivo é apresentar ao aluno um fluxo introdutório que permita obter o código-fonte de um programa, compilá-lo, gerar um pacote `.deb` e instalá-lo localmente.
>                                                                              
> Este manual complementa o conteúdo apresentado nas aulas, mantendo o foco nos procedimentos necessários para realizar essas atividades.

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
a partir dela.  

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

Para os procedimentos apresentados neste manual, serão utilizadas inicialmente:


```bash
apt-get update
apt-get install devscripts debhelper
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

# 6. Preparação do código-fonte upstream

> __EXTRA:__ os trechos marcados como EXTRA são complementares. Alguns __não constam__ nas videoaulas; outros constam, mas tratam de assuntos além do escopo deste manual, como a produção de pacotes para o próprio Debian, e podem ser ignorados por quem quer apenas compilar e empacotar para o FaTech.
>
> Esta seção, em particular, não consta nas aulas com Docker. O caminho que parte do código-fonte de um programa e gera o diretório `debian` com o `dh_make` vem do material __Empacotamento de Software no Debian__, do mesmo autor (versão 3.6), indicado na nota final deste manual.

A construção de um pacote começa antes da execução do compilador.

É necessário obter o código-fonte correto e transformá-lo em um pacote-fonte Debian, acrescentando o diretório `debian`, que descreve como o programa deve ser construído e empacotado.

O projeto original de um programa, de onde vem o seu código-fonte, é chamado de _upstream_.

## 6.1. Obtenção do código-fonte upstream

O código-fonte deve ser obtido no site ou no repositório oficial do projeto, normalmente em um arquivo compactado, como `programa-1.0.tar.gz`.

Dentro do container de trabalho:

```bash
apt-get install wget
wget https://exemplo.org/programa-1.0.tar.gz
```

O endereço acima é apenas um exemplo. Use o endereço do programa que você quer empacotar.

Antes de prosseguir, confira:

- A versão do programa que foi baixada.
- A integridade do arquivo. Se o projeto divulga uma soma de verificação, compare-a com o resultado de `sha256sum programa-1.0.tar.gz`.
- A licença do programa, que será informada ao `dh_make` na seção 6.2.

O nome do arquivo deve seguir o padrão `nome-versão.tar.gz`, em minúsculas. Extraia o código-fonte e entre no diretório criado:

```bash
tar -xf programa-1.0.tar.gz
cd programa-1.0
```

O diretório do projeto precisa se chamar `nome-versão`, como `programa-1.0`. Se o projeto usar outro nome, renomeie o diretório antes de continuar.

Leia os arquivos `README` e `INSTALL` do projeto: eles dizem como o programa é compilado e de quais bibliotecas e ferramentas ele depende. Essas dependências serão declaradas no pacote (seção 7.1).

__Programas que já existem no Debian.__ O comando `apt-get source NOME_DO_PACOTE`, utilizado nas aulas, obtém o pacote-fonte de um programa que já está nos repositórios Debian, incluindo o diretório `debian` pronto. Ele exige que as entradas `deb-src` estejam habilitadas no APT e não serve para um programa que ainda não foi empacotado.

## 6.2. Preparação do diretório Debian

O diretório `debian` reúne os arquivos que descrevem como o código-fonte é transformado em pacote. A ferramenta `dh_make` cria uma estrutura inicial para ele, a partir do código-fonte já extraído.

Instale-a:

```bash
apt-get install dh-make
```

O `dh_make` registra o nome e o e-mail de quem empacota. Defina-os antes, de preferência sem acentos nem cedilha:

```bash
export DEBFULLNAME="Seu Nome Completo"
export DEBEMAIL="seu@email.exemplo"
```

Dentro do diretório do projeto (`programa-1.0`), execute:

```bash
dh_make -f ../programa-1.0.tar.gz -c gpl3
```

- `-f` indica o arquivo original do código-fonte. O `dh_make` o utiliza para criar, no diretório acima, o arquivo `programa_1.0.orig.tar.gz`.
- `-c` informa a licença do programa (por exemplo `gpl2`, `gpl3`, `bsd` ou `mit`). A lista completa está em `man dh_make`.

O `dh_make` pergunta o tipo de pacote: pressione `s` (binário único), adequado a um programa simples. Depois, confira os dados exibidos e confirme com Enter.

O diretório `debian` criado contém, entre outros, os arquivos abaixo:

| Arquivo            | Finalidade                                                      |
|--------------------|-----------------------------------------------------------------|
| `debian/control`   | Descreve os pacotes-fonte e binários, dependências e metadados. |
| `debian/changelog` | Registra versões, alterações e informações de manutenção.       |
| `debian/rules`     | Define as regras de construção.                                 |
| `debian/copyright` | Registra informações de direitos autorais e licenciamento.      |
| `debian/*.ex`      | Arquivos de exemplo, que normalmente não serão utilizados.      |

Remova os arquivos de exemplo (extensão `.ex`). Se ficarem, podem gerar erros na análise com o `lintian` (seção 7.3):

```bash
rm -f debian/*.ex debian/*.EX
```

Em seguida, edite os arquivos que vieram com texto de modelo:

- `debian/control`: substitua os trechos entre `<` e `>`. Em `Homepage`, informe o endereço do projeto ou apague a linha. Em `Description`, escreva uma descrição curta, que não comece com o nome do pacote. Troque também `Section: unknown` por uma seção adequada, como `utils`.
- `debian/copyright`: informe o autor e a licença do programa.
- `debian/rules`: para programas simples, com `Makefile` ou `configure`, o arquivo gerado costuma bastar. Se o programa instalar em `/usr/local`, veja a seção 7.2.

## 6.3. Changelog e metadados

O arquivo `debian/changelog` identifica a versão do pacote. O `dh_make` cria a primeira entrada, parecida com esta:

```text
programa (1.0-1) UNRELEASED; urgency=medium

  * Initial release. (Closes: #nnnn)  <nnnn is the bug number of your ITP>

 -- Seu Nome <seu@email.exemplo>  Tue, 22 Dec 2026 23:36:52 +0000
```

A versão `1.0-1` junta a versão do programa (`1.0`) com a revisão do pacote Debian (`-1`).

Edite a linha `Initial release...` com uma descrição curta, como `* Primeiro pacote para o FaTech.`. O trecho `Closes: #nnnn` refere-se a bugs do Debian e não se aplica aqui. Depois dessa edição, o `lintian` pode exibir o aviso `initial-upload-closes-no-bugs`, que pode ser ignorado.

Visualize o resultado com:

```bash
cat debian/changelog
```

O changelog não é apenas um arquivo informativo: ele participa diretamente da identificação da versão do pacote.

---

# 7. Construção e validação de pacotes

## 7.1. Dependências de construção

Antes de construir um pacote, é necessário instalar as ferramentas e as dependências exigidas pelo programa.

As ferramentas gerais de construção são:

```bash
apt-get install build-essential fakeroot
```

As dependências específicas do programa (bibliotecas, arquivos de cabeçalho e outras ferramentas) estão descritas na documentação do projeto, geralmente nos arquivos `README` ou `INSTALL`. Instale-as com o `apt-get install`.

Depois, declare-as no campo `Build-Depends` do arquivo `debian/control`, separadas por vírgulas:

```text
Build-Depends:
 debhelper-compat (= 13),
 libexemplo-dev,
 pkg-config
```

Os nomes `libexemplo-dev` e `pkg-config` são apenas exemplos.

Se alguma dependência declarada estiver faltando, o `debuild` é interrompido com a mensagem `Unmet build dependencies`, que lista os pacotes ausentes. Instale-os e execute o comando novamente.

## 7.2. Construção com debuild

Os arquivos de empacotamento precisam estar preenchidos (seções 6.2 e 6.3). Dentro do diretório do projeto, para construir os pacotes binários localmente, utilize:

```bash
debuild -b -us -uc
```

A opção `-b` solicita a construção dos pacotes binários. As opções `-us` e `-uc` dispensam a assinatura do pacote-fonte e do arquivo `.changes`, que exigiria uma chave GPG, durante essa construção local.

Os arquivos `.deb` gerados são gravados no diretório acima do diretório do projeto. Confira os nomes e a arquitetura dos arquivos produzidos antes de prosseguir.

__Programas que instalam em `/usr/local`.__ Muitos programas simples, com um `Makefile` próprio, instalam por padrão em `/usr/local`, diretório reservado ao administrador da máquina e que pacotes Debian não devem usar. Nesse caso, a construção termina com um erro como `dh_usrlocal: error: ... is not a directory`. A solução é pedir que o programa seja instalado em `/usr`, acrescentando ao final do arquivo `debian/rules` as linhas abaixo (a segunda linha começa com uma tabulação, e não com espaços):

```make
override_dh_auto_install:
	dh_auto_install -- PREFIX=/usr
```

Isso funciona quando o `Makefile` do programa usa a variável `PREFIX`. Se ele usar outro nome (como `prefix`), ajuste de acordo.

## 7.3. Conferência do pacote

Depois da construção, examine os arquivos gerados e verifique os metadados:

```bash
dpkg-deb --info ../PACOTE.deb
dpkg-deb --contents ../PACOTE.deb
```

O segundo comando lista os arquivos que serão instalados. Confira os caminhos: um programa deve aparecer em `/usr/bin` (ou em outro diretório dentro de `/usr`), e nunca em `/usr/local`.

Também é possível analisar o pacote com o `lintian`. Se ele ainda não estiver instalado, instale-o antes:

```bash
apt-get install lintian
lintian ../PACOTE.deb
```

Examine os avisos (`W:`) e erros (`E:`) apresentados. Avalie cada resultado antes de considerar o pacote pronto para instalação.

Alguns erros comuns, quando se parte do `dh_make`:

- `copyright-contains-dh_make-todo-boilerplate`: o arquivo `debian/copyright` ainda tem o texto de modelo.
- `description-starts-with-package-name`: a descrição em `debian/control` não deve começar com o nome do pacote.
- `doc-base-file-references-missing-file`: sobraram arquivos de exemplo `.ex` em `debian`, que devem ser removidos (seção 6.2).

---

# 8. Testes em ambientes limpos

Um dos pontos mais importantes das aulas é a verificação do pacote em um ambiente  
limpo.  

Um pacote pode funcionar no ambiente em que foi construído porque esse ambiente   
já possui bibliotecas, ferramentas e dependências adicionais.  

Isso pode esconder problemas.  

Para reduzir esse risco, o palestrante  demonstra a instalação do pacote em um   
container criado a partir de uma imagem-base limpa.  

## 8.1. Instalação do pacote

Primeiro, o pacote construído precisa ser disponibilizado dentro do container de testes.

O Docker oferece o comando `docker cp` para copiar arquivos entre o hospedeiro e um container, nos dois sentidos. Dois containers não trocam arquivos diretamente: o pacote construído no container de trabalho precisa passar antes pelo hospedeiro.

Crie o container de testes a partir da imagem-base limpa, com o nome `container-testes` (por exemplo, `docker run -it --name container-testes IMAGEM_BASE /bin/bash`). Depois, em outro terminal do hospedeiro, traga o pacote do container de trabalho:

```bash
docker cp pacote-trabalho:/caminho/do/pacote.deb .
```

E copie-o para o container de testes:

```bash
docker cp pacote.deb container-testes:/tmp/
```

Depois, dentro do container de testes:

```bash
apt-get update
apt-get install /tmp/pacote.deb
```

A instalação permite verificar se o pacote pode ser instalado e se as dependências necessárias são resolvidas corretamente.

Esse procedimento ajuda a detectar dependências que estavam disponíveis no ambiente de construção, mas não foram declaradas corretamente.

## 8.2. Remoção do pacote

> __EXTRA:__ esta seção não consta nas videoaulas.

Depois de testar a instalação, remova o pacote no mesmo container de testes:

```bash
apt-get remove NOME_DO_PACOTE
```

O `apt-get remove` mantém os arquivos de configuração do pacote. Para removê-los também, utilize `apt-get purge NOME_DO_PACOTE`.

Depois da remoção, confirme que o programa não está mais disponível (por exemplo, com `which NOME_DO_PROGRAMA`). Erros durante a remoção indicam problemas nos scripts do pacote.

## 8.3. Limitações com aplicações gráficas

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

---

# 9. Segurança e boas práticas

O uso de containers não elimina a necessidade de cuidados de segurança.  

Um  container  fornece  isolamento,  mas  não  equivale  a uma máquina virtual   
completamente independente.  

## 9.1. Cuidado com imagens de terceiros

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

# 10. Fluxo de trabalho completo

Esta seção reúne os procedimentos em uma sequência voltada à construção e ao
teste local de um pacote binário.

## Etapa 1 — Preparar a imagem-base

Obter uma imagem Debian apropriada ou construir um sistema mínimo com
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
apt-get install devscripts debhelper build-essential fakeroot dh-make lintian wget
```

Instalar também as dependências específicas do programa.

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

## Etapa 5 — Obter o código-fonte upstream

Baixar o código-fonte do site oficial do projeto, conferir a versão e a integridade do arquivo, extraí-lo e entrar no diretório do projeto:

```bash
wget https://exemplo.org/programa-1.0.tar.gz
tar -xf programa-1.0.tar.gz
cd programa-1.0
```

## Etapa 6 — Preparar os arquivos de empacotamento

Gerar o diretório `debian`:

```bash
dh_make -f ../programa-1.0.tar.gz -c gpl3
```

Remover os arquivos de exemplo:

```bash
rm -f debian/*.ex debian/*.EX
```

Editar `debian/control`, `debian/changelog` e `debian/copyright`, substituindo os trechos de modelo, e declarar as dependências de construção e de execução necessárias.

## Etapa 7 — Instalar as dependências

Instalar as dependências de construção exigidas pelo projeto e verificar se o
ambiente corresponde à versão Debian desejada.

## Etapa 8 — Construir o pacote binário

```bash
debuild -b -us -uc
```

## Etapa 9 — Conferir o resultado

Verificar os arquivos `.deb` produzidos, seus metadados e seu conteúdo. Executar
também uma análise local com `lintian`.

## Etapa 10 — Testar em um ambiente limpo

Criar um container a partir da imagem-base, com o nome `container-testes`.

Trazer o pacote do container de trabalho para o hospedeiro e copiá-lo para o ambiente de testes:

```bash
docker cp pacote-trabalho:/caminho/do/pacote.deb .
docker cp pacote.deb container-testes:/tmp/
```

Dentro do container, instalar:

```bash
apt-get update
apt-get install /tmp/pacote.deb
```

Executar os testes aplicáveis e verificar o funcionamento do programa. Em seguida, remover o pacote:

```bash
apt-get remove NOME_DO_PACOTE
```

## Etapa 11 — Registrar o resultado

Documentar:

- Versão do pacote.
- Versão Debian utilizada.
- Resultado da construção.
- Resultado dos testes.
- Problemas encontrados.
- Alterações necessárias.

---

# 11. Referência rápida de comandos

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
| `docker cp` | Copiar arquivos entre hospedeiro e container, nos dois sentidos. |

## Debian e empacotamento

| Comando | Finalidade |
|---|---|
| `debootstrap` | Criar um sistema Debian mínimo. |
| `apt-get update` | Atualizar os índices de pacotes. |
| `apt-get upgrade` | Atualizar pacotes instalados. |
| `apt-get install` | Instalar ferramentas, dependências ou um pacote `.deb` local. |
| `apt-get remove` | Remover um pacote instalado. |
| `apt-get purge` | Remover um pacote e seus arquivos de configuração. |
| `apt-get clean` | Remover arquivos do cache de pacotes. |
| `dh_make -f ../fonte.tar.gz -c licença` | Gerar a estrutura inicial do diretório `debian`. |
| `debuild -b -us -uc` | Construir pacotes binários localmente. |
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

# 13. Glossário

Termos usados neste manual, em ordem alfabética. Alguns deles têm sentido mais amplo em outros contextos; aqui estão explicados como o manual os utiliza.

| Termo | Significado |
|---|---|
| APT | Sistema de gerenciamento de pacotes do Debian. Comandos como `apt-get install` baixam e instalam pacotes a partir de repositórios. |
| Arquitetura | Tipo de processador para o qual um pacote é construído, como `amd64`. |
| `Build-Depends` | Campo do arquivo `debian/control` em que se declaram as dependências de construção. |
| Changelog | Arquivo `debian/changelog`, que registra as versões do pacote e as alterações feitas. |
| Chave GPG | Par de chaves usado para assinar pacotes. Não é necessária neste manual, por isso o `debuild` é usado com `-us -uc`. |
| Container | Ambiente isolado criado a partir de uma imagem Docker. Compartilha o kernel do hospedeiro, e suas alterações não modificam a imagem original. |
| `debian` (diretório) | Diretório com os arquivos que descrevem como o código-fonte vira pacote (`control`, `changelog`, `rules`, `copyright` e outros). |
| `debootstrap` | Ferramenta que instala um sistema Debian mínimo dentro de um diretório. |
| Dependência | Pacote de que outro precisa. Pode ser necessário para executar o programa (dependência de execução) ou só para compilá-lo (dependência de construção). |
| Docker | Tecnologia de containers, que executa aplicações em ambientes isolados. |
| Hospedeiro (host) | O computador, ou o sistema operacional, em que o Docker está instalado e os containers são executados. |
| Imagem | Modelo a partir do qual os containers são criados. |
| Imagem-base | Imagem Debian limpa, guardada sem modificações para servir de ponto de partida. |
| Jaula | Ambiente isolado para construir pacotes, tradicionalmente criado com `debootstrap` e `chroot`. Neste manual, o container cumpre esse papel. |
| Kernel | Núcleo do sistema operacional, que controla o hardware e os processos. |
| Lintian | Ferramenta que analisa pacotes Debian e aponta erros (`E:`) e avisos (`W:`). |
| Mantenedor | Pessoa responsável por manter um pacote. |
| Pacote binário (`.deb`) | Arquivo de instalação do Debian, pronto para ser instalado com o `apt-get install`. |
| Pacote-fonte | Conjunto formado pelo código-fonte do programa e pelos arquivos de empacotamento (o diretório `debian`), usado para construir os pacotes binários. |
| Repositório | Servidor que armazena pacotes Debian, configurado no APT. |
| Sid e stable | `stable` é a versão estável do Debian; `sid` (também chamada de `unstable`) é a versão de desenvolvimento, onde chegam as versões mais novas dos pacotes. |
| Soma de verificação (checksum) | Valor calculado a partir de um arquivo (por exemplo, com `sha256sum`), usado para conferir que ele não foi corrompido nem alterado. |
| Tag | Etiqueta que identifica a versão de uma imagem, escrita depois dos dois-pontos, como em `debian:13`. |
| Upstream | Projeto original de um programa, de onde vem o seu código-fonte. |

---

## Nota sobre a origem e a atualização deste material

Este manual foi organizado a partir de duas aulas de Eriberto Mota Filho sobre empacotamento Debian com Docker, gravadas em 2019.

A preparação do código-fonte e do diretório `debian` (seção 6) baseia-se, além disso, no material __Empacotamento de Software no Debian__ (versão 3.6, de 16 de junho de 2023), do mesmo autor.

Os exemplos preservam a abordagem demonstrada nas aulas, mas não pretendem reproduzir integralmente cada comando executado durante as gravações.

As versões das ferramentas, os repositórios, as imagens e os serviços de integração podem ter mudado desde então.

Antes de utilizar os procedimentos em um ambiente de produção, consulte a documentação atual do Debian, do Docker e das ferramentas de empacotamento envolvidas.

