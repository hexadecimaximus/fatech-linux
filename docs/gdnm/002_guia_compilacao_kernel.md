# 002 — Guia de compilação e empacotamento do kernel Linux

__Sistema de referência:__ Debian GNU/Linux 12 (Bookworm)  
__Arquitetura utilizada nos exemplos:__ amd64  
__Formato dos pacotes:__ Debian (`.deb`)

---

## 1. Introdução

O kernel Linux é o componente central do sistema operacional, responsável pelo   
gerenciamento de hardware, memória, processos, dispositivos e comunicação entre   
os diferentes componentes do sistema.  

Embora  o  Debian  forneça kernels pré-compilados, pode haver situações em que   
seja necessário compilar um kernel personalizado, por exemplo:  

- Adicionar suporte a um dispositivo específico.  
- Habilitar ou desabilitar determinados recursos.  
- Incorporar correções ou patches.  
- Experimentar configurações específicas do kernel.  
- Estudar seu funcionamento e sua organização interna.  

Este  guia  apresenta  um  procedimento  para  obter  o código-fonte do kernel   
disponibilizado pelo Debian, configurar suas opções, compilá-lo e gerar pacotes   
`.deb` para instalação e manutenção pelo gerenciador de pacotes.  

__Importante:__ este procedimento foi elaborado tendo como referência o Debian   
12 (Bookworm). Os  nomes  dos  pacotes,  versões e dependências podem mudar em   
outras versões do Debian.  

## 2. Preparação do sistema

Antes de começar, atualize a lista de pacotes:  

```bash
sudo apt update
```

Instale as ferramentas necessárias à compilação:  

```bash
sudo apt install \
    build-essential \
    bison \
    flex \
    libelf-dev \
    libncurses-dev \
    libssl-dev \
    bc \
    cpio \
    debhelper \
    dwarves \
    fakeroot \
    kmod \
    rsync
```

Esses pacotes fornecem o compilador, ferramentas  de construção, bibliotecas e   
utilitários utilizados durante a configuração e compilação do kernel.  

O pacote `libncurses-dev` é necessário para utilizar a interface de configuração   
`make menuconfig`.  

Para gerar os pacotes `.deb` (seção 7), também são necessárias as ferramentas   
de empacotamento do Debian:  

- `debhelper`: fornece o nível de compatibilidade (`debhelper-compat`) exigido   
pelos arquivos de empacotamento que o kernel gera. O `debhelper-compat` é um   
pacote virtual, fornecido pelo próprio `debhelper`.  
- `fakeroot`: permite montar os pacotes sem privilégios de administrador.  
- `bc`, `cpio`, `kmod` e `rsync`: utilizados durante a compilação e o   
empacotamento.  
- `dwarves`: fornece o `pahole`, necessário quando a configuração inclui as   
informações de depuração BTF.  

## 3. Obtendo o código-fonte do kernel

No Debian 12, o pacote `linux-source-6.1` disponibiliza o código-fonte da série   
6.1, acompanhada das modificações aplicadas pela equipe do Debian.  

Instale o pacote:  

```bash
sudo apt install linux-source-6.1
```

O arquivo compactado será disponibilizado em:  

```text
/usr/src/linux-source-6.1.tar.xz
```

Crie um diretório de trabalho para a compilação:  

```bash
mkdir -p ~/kernel-build
cd ~/kernel-build
```

Extraia o código-fonte:  

```bash
tar -xaf /usr/src/linux-source-6.1.tar.xz
```

Entre no diretório criado:  

```bash
cd linux-source-6.1
```

A partir deste momento, os comandos de compilação deverão ser executados dentro   
do diretório do código-fonte.  

## 4. Preparando o código-fonte

Antes  de  configurar  o  kernel,  remova arquivos temporários e configurações   
eventualmente existentes:  

```bash
make mrproper
```

Esse comando  remove  arquivos  gerados em compilações anteriores, incluindo o   
arquivo `.config`.  

__Atenção:__ se  já  existir  uma  configuração  personalizada que você deseja   
preservar, faça uma cópia antes de executar esse comando.  

## 5. Obtendo uma configuração inicial

Uma  configuração  inicial  pode ser  obtida  a partir do kernel atualmente em   
execução.  

Primeiro, identifique sua versão:  

```bash
uname -r
```

Verifique se existe um arquivo de configuração correspondente em `/boot`:  

```bash
ls /boot/config-*
```

Copie a configuração do kernel em execução:  

```bash
cp /boot/config-$(uname -r) .config
```

Essa configuração servirá como ponto de partida para a construção do novo kernel.  

Caso o arquivo  correspondente  não exista,  será  necessário  utilizar  outra   
configuração ou gerar uma configuração padrão com:  

```bash
make defconfig
```

## 6. Ajustando a configuração

Antes de  iniciar a compilação, atualize a configuração existente para que ela   
seja compatível com as opções disponíveis no código-fonte:  

```bash
make olddefconfig
```

Esse comando preserva as opções já conhecidas e atribui valores padrão às novas   
opções que não estavam presentes na configuração anterior.  

Para personalizar os recursos do kernel, execute:  

```bash
make menuconfig
```

Será apresentada  uma  interface textual que permite habilitar, desabilitar ou   
selecionar diferentes funcionalidades.  

As opções podem ser configuradas como:  

- `<*>`: recurso incorporado diretamente ao kernel.  
- `<M>`: recurso compilado como módulo.  
- `< >`: recurso desabilitado.  

Recomenda-se cuidado ao alterar opções relacionadas a:  

- Controladores de armazenamento.  
- Sistemas de arquivos.  
- Controladores USB.  
- Dispositivos de rede.  
- Suporte a criptografia.  
- Gerenciamento de energia.  
- Inicialização e carregamento de módulos.  

Desabilitar um  recurso  necessário ao funcionamento do sistema pode impedir a   
inicialização ou causar problemas com dispositivos.  
Este guia não abordará individualmente as opções de  configuração do kernel. A   
escolha dos recursos depende das características do hardware e das necessidades   
de cada usuário. Além disso, a organização das opções pode mudar entre diferentes   
versões do kernel.  
Ao terminar, salve a configuração e saia do menu.  

### 6.1. Sobre make localmodconfig

Existe também o comando:  

```bash
make localmodconfig
```

Ele tenta  reduzir  a  configuração  do kernel com base nos módulos atualmente   
carregados no sistema.  

Embora possa  diminuir  o número de módulos compilados, seu uso exige cautela:   
dispositivos que não estejam  conectados ou recursos cujos módulos não estejam   
carregados durante a execução podem ser excluídos da configuração.  

Por  esse motivo, não é recomendado utilizá-lo indiscriminadamente em máquinas   
que precisam oferecer suporte a diferentes dispositivos.  

Para  uma  primeira  compilação, é mais seguro manter a configuração do kernel   
funcional e realizar alterações específicas pelo `menuconfig`.  

## 7. Compilando e empacotando o kernel

Com  a  configuração  concluída,  inicie  a compilação e a geração dos pacotes   
Debian:  

```bash
make -j"$(nproc)" LOCALVERSION=-custom bindeb-pkg
```

Explicação dos parâmetros:  

- `-j"$(nproc)"`: utiliza a quantidade de processadores lógicos disponíveis para   
paralelizar a compilação.  
- `LOCALVERSION=-custom`:  adiciona  um  identificador  à  versão  do  kernel,   
diferenciando-o do kernel original.  
- `bindeb-pkg`:  executa  o  processo de compilação e empacotamento em formato   
Debian.  

A compilação deve ser executada como usuário comum, e não como `root`.  

O  processo  pode  consumir  bastante  memória,  espaço  em  disco  e tempo de   
processamento. Não interrompa a compilação enquanto ela estiver em andamento.  

Se a compilação for interrompida logo no início, com uma mensagem como   
`dpkg-checkbuilddeps: error: Unmet build dependencies`, faltam pacotes de   
compilação. Consulte a seção 7.2.  

### 7.1. Pacotes gerados

Ao finalizar, os pacotes serão encontrados no diretório imediatamente superior   
ao código-fonte.  

Examine os arquivos gerados:  

```bash
ls -lh ../*.deb
```

Dependendo  da  configuração  e  dos recursos habilitados, poderão ser gerados   
pacotes como:  

- `linux-image`: contém a imagem do kernel e seus módulos.  
- `linux-headers`:  contém  os  cabeçalhos necessários à compilação de módulos   
externos.  
- `linux-image-dbg`: contém símbolos de depuração, quando habilitados.  
- `linux-libc-dev`: contém cabeçalhos do kernel utilizados no desenvolvimento de   
aplicações em espaço de usuário.  

Nem todos esses pacotes necessariamente serão gerados em todas as compilações.  

### 7.2. Erro de dependências de compilação

Antes de compilar, o `make bindeb-pkg` gera o diretório `debian/` dentro do   
código-fonte e o `dpkg-buildpackage` confere se as dependências de compilação   
estão instaladas. Se alguma faltar, o processo é interrompido com uma mensagem   
como:  

```text
dpkg-checkbuilddeps: error: Unmet build dependencies: debhelper-compat (= 12)
```

Isso costuma acontecer em um sistema recém-instalado, em que o `debhelper` ainda   
não está presente. Instale-o, junto com as demais ferramentas da seção 2:  

```bash
sudo apt install debhelper fakeroot build-essential
```

Se o erro citar outro pacote (por exemplo `bc`, `cpio`, `flex` ou `libssl-dev`),   
instale-o com `sudo apt install` (ignore o sufixo `:native`, se houver) e   
execute o `make` novamente.  

#### Se o erro persistir e citar a versão do debhelper-compat

Caso, mesmo com o `debhelper` instalado, o erro continue reclamando da versão   
(`debhelper-compat (= 12)`), é possível ajustar o nível de compatibilidade no   
arquivo `debian/control`, gerado dentro do diretório do código-fonte, para o   
nível oferecido pelo `debhelper` do seu sistema (aqui, 13):  

```bash
sed -i 's/debhelper-compat (= 12)/debhelper-compat (= 13)/' debian/control
grep "debhelper-compat" debian/control
```

O `grep` deve mostrar a linha com `debhelper-compat (= 13)`. Em seguida, execute   
novamente o comando de compilação da seção 7.  

__Atenção:__ o `debian/control` é gerado pelo próprio `make bindeb-pkg`, e o   
comando pode recriá-lo a cada execução, desfazendo a alteração. Se o `grep`   
mostrar que o valor voltou para `(= 12)`, o ajuste foi desfeito. Nesse caso, o   
caminho é garantir que o `debhelper` esteja instalado, como descrito acima.  

#### Alternativa sem pacotes .deb

Se preferir não usar o empacotamento, é possível instalar o kernel diretamente   
após a compilação:  

```bash
make -j"$(nproc)"
sudo make modules_install install
```

Os arquivos instalados dessa forma ficam fora do controle do gerenciador de   
pacotes, o que dificulta a atualização e a remoção. Por isso, o uso de   
`bindeb-pkg` continua sendo o procedimento recomendado neste guia.  

## 8. Instalando o kernel personalizado

Antes da instalação, identifique os pacotes gerados:  

```bash
ls -lh ../*.deb
```

Para identificar os nomes e as versões dos pacotes:  

```bash
dpkg-deb -f ../NOME-EXATO.deb Package Version Architecture
```

Escolha o pacote `linux-image` correspondente ao kernel personalizado.  

Se  também  desejar instalar os cabeçalhos, selecione o pacote `linux-headers`   
correspondente.  

A instalação pode ser realizada pelo APT:  

```bash
sudo apt install ../linux-image-VERSAO.deb
```

Substitua `VERSAO` pelo nome real do arquivo gerado.  

Se desejar instalar também os cabeçalhos:  

```bash
sudo apt install \
    ../linux-image-VERSAO.deb \
    ../linux-headers-VERSAO.deb
```

O  APT  realizará  a  instalação  dos  pacotes  locais e tentará resolver suas   
dependências.  

Durante  a  instalação,  os  scripts  dos  pacotes poderão gerar o initramfs e   
atualizar a configuração do GRUB.  

__Não remova o kernel anterior.__  Mantenha  pelo  menos  um  kernel funcional   
instalado  para  permitir a recuperação do sistema caso o kernel personalizado   
apresente problemas.  

## 9. Verificando a instalação

Após a instalação, verifique se o pacote foi registrado:  

```bash
dpkg -l | grep linux-image
```

Verifique também os arquivos instalados em `/boot`:  

```bash
ls -lh /boot
```

Confirme se o GRUB reconheceu o novo kernel:  

```bash
grep -E "^menuentry " /boot/grub/grub.cfg
```

Se tudo estiver correto, reinicie o sistema:  

```bash
sudo reboot
```

Após a inicialização, verifique a versão do kernel em execução:  

```bash
uname -r
```

O resultado deverá apresentar a versão personalizada, incluindo o identificador   
`-custom`, caso ele tenha sido incorporado corretamente.  

## 10. Cuidados e recuperação

Compilar  e  instalar  um kernel personalizado exige atenção. Uma configuração   
incorreta pode causar problemas de inicialização, perda de suporte a dispositivos   
ou falhas em módulos externos.  

Considere as seguintes recomendações:  

1. Mantenha o kernel original instalado.  
2. Não remova o kernel funcional antes de testar o novo.  
3. Verifique se o initramfs foi gerado corretamente.  
4. Confirme se o GRUB possui uma entrada para o kernel anterior.  
5. Faça backup dos arquivos importantes antes de alterações significativas.  
6. Evite desabilitar módulos sem conhecer suas dependências.  
7. Teste o  kernel  em uma máquina virtual antes de utilizá-lo em equipamentos  
de produção.  

Caso o novo  kernel  não  inicialize,  utilize  o  menu  avançado do GRUB para   
selecionar uma versão anterior.  

### 10.1. Secure Boot

Em máquinas  com  UEFI  Secure  Boot  habilitado,  kernels  personalizados sem   
assinatura  confiável  podem não ser aceitos pelo firmware ou pela política de   
inicialização do sistema.  

Nesse  cenário,  será  necessário avaliar a assinatura do kernel e a cadeia de   
confiança do Secure Boot, ou configurar adequadamente o ambiente de inicialização.  

O procedimento deste guia não cobre a assinatura do kernel personalizado.  

## 11. Considerações finais

A  compilação  de  um  kernel  personalizado  permite   compreender  melhor  o   
funcionamento interno do Linux e adaptar o sistema a necessidades específicas.  

O  uso  do  alvo  `bindeb-pkg`  facilita  a  integração do kernel compilado ao   
gerenciamento  de  pacotes do Debian, evitando a instalação manual de arquivos   
espalhados pelo sistema.  

A geração de pacotes `.deb` também permite manter o kernel instalado de maneira   
organizada, facilitando sua identificação, atualização e remoção.  

Entretanto,  a  personalização deve ser realizada com cuidado. Um kernel menor   
ou com menos  módulos  não é  necessariamente mais rápido ou mais seguro. Cada   
alteração  deve  ter  uma  justificativa  técnica  e  ser testada antes de ser   
utilizada em um ambiente definitivo.  

---

## Fontes e referências

Este guia se baseia nas fontes abaixo, reescritas e adaptadas ao FaTech:  

- Mauricio Ferrari (LinuxProativo), _Compilando um Kernel customizado a partir   
  do código-fonte do Kernel do Debian 12_, publicado em 21/07/2024, no Viva o Linux:  
  <https://www.vivaolinux.com.br/artigo/Compilando-um-Kernel-customizado-a-partir-do-codigo-fonte-do-Kernel-do-Debian-12/?pagina=2>

- Debian Linux Kernel Handbook, seção _Common kernel-related tasks_:  
  <https://kernel-team.pages.debian.net/kernel-handbook/ch-common-tasks.html>

- Debian Administrator's Handbook, seção _Compiling a Kernel_:  
  <https://www.debian.org/doc/manuals/debian-handbook/sect.kernel-compilation.en.html>

- Código-fonte do kernel Linux, `scripts/package/mkdebian` (dependências de   
  compilação geradas pelo `make bindeb-pkg`), conforme o patch discutido em:  
  <https://lore.kernel.org/r/20231226135243.1393780-6-masahiroy@kernel.org>

__Observação:__ os comandos e procedimentos  deste manual foram adaptados para   
fins didáticos. O sistema de referência é o Debian 12 (Bookworm), e não se deve   
presumir que todos os passos sejam idênticos em outras versões do Debian.  
