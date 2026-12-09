# Guia de chaves para mantenedores do FaTech

Este guia se baseia nas fontes abaixo, reescritas e adaptadas ao FaTech:  

- Guia Foca GNU/Linux, de Gleydson Mazioli da Silva:  
  <https://www.guiafoca.org/guiaonline/avancado/ch20s05.html>  
- Eriberto Wiki, "Usando o GnuPG", de João Eriberto Mota Filho, sob licença  
  CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>):  
  <https://eriberto.pro.br/wiki/index.php?title=Usando_o_GnuPG>  

> [!NOTE]  
> Este  guia  foi redigido com apoio de IA (Claude Sonnet 5.5) e revisado pelo   
> mantenedor, conforme a política de uso de IA do projeto.  

No FaTech, quem se  torna  mantenedor  assina  o que entrega: commits, tags e,   
quando o programa não existir nos repositórios oficiais  do Debian, os pacotes   
que  forem  adicionados  à  distro.  A  assinatura   serve   para   documentar   
__quem fez o quê__ e  para  que  qualquer  pessoa  possa  conferir  a autoria.  

Este guia leva você, passo a passo, da criação da sua chave até o uso no dia a   
dia.  
Ele foi pensado para quem nunca usou o GnuPG (GPG).  

> Os passos usam o terminal do FaTech/Debian. No Windows, instale o  
> [Gpg4win] <https://www.gpg4win.org>, que traz o GnuPG e o Kleopatra (interface  
> gráfica). Os comandos `gpg` funcionam da mesma forma.  

## Resumo para quem tem pressa

```bash
# 1. Criar a chave (ed25519, validade de 1 ano)
gpg --quick-generate-key "Nome Sobrenome <seu-email@exemplo.com>" ed25519 sign 1y

# 2. Ver o fingerprint (anote os 40 caracteres)
gpg --fingerprint seu-email@exemplo.com

# 3. Gerar o certificado de revogação e guardá-lo fora do computador
gpg --output revoga-FINGERPRINT.asc --gen-revoke FINGERPRINT

# 4. Exportar a chave pública para enviar ao projeto
gpg --armor --export FINGERPRINT > nome-sobrenome.asc

# 5. Configurar o Git para assinar tudo
git config --global user.signingkey FINGERPRINT
git config --global commit.gpgsign true
```

> [!TIP]  
> Para fins de organização, considere usar emails cujo domínio seja  
> `@fatec.sp.gov.br` ou `@aluno.cps.sp.gov.br`  

Os detalhes, os cuidados e o porquê de cada passo estão nas seções a seguir.  

---

## 1. Conceitos básicos

- __Par de chaves.__ O GPG cria duas chaves ligadas entre si: a __pública__, que  
  você distribui, e a __privada__, que fica só com você e nunca é compartilhada.  
  Quem tem a chave pública consegue conferir o que foi assinado com a privada.  
- __Assinatura.__ Ao assinar um arquivo ou um commit, você usa a chave privada.  
  Quem receber usa a chave pública para confirmar a origem e verificar que nada  
  foi alterado depois.  
- __Passphrase (frase-senha).__ Protege a chave privada. Pode ter espaços e não  
  tem limite de tamanho. Use uma frase longa e fácil de lembrar, e não uma senha  
  curta.  
- __Chaveiro.__ É  o  conjunto  das  chaves  que o seu GPG conhece: a sua e as   
  públicas  de  outras  pessoas.  Fica  em  `~/.gnupg`  e pode ser listado com  
  `gpg --list-keys`.  
- __Fingerprint (impressão digital).__ Código de 40 caracteres que identifica a  
  chave. É ele que se compara para ter certeza de que a chave é a certa.  
- __Certificado de revogação.__ Arquivo  que,  quando  publicado,  avisa que a   
  chave  não  deve  mais  ser  usada. Precisa ser criado __antes__ de qualquer   
  problema, porque revogar exige a passphrase.  

---

## 2. Instalação

No Debian/FaTech o GnuPG normalmente já vem instalado. Confira:  

```bash
gpg --version
```

Se o comando não existir:  

```bash
sudo apt install gnupg
```

Na primeira execução, o GPG cria a pasta `~/.gnupg`, onde ficam as chaves.  
O armazenamento interno dessa pasta varia entre as versões do GnuPG. Por isso,  
__nunca faça backup copiando arquivos de `~/.gnupg`__: use os comandos de  
exportação da seção 6.  

---

## 3. Criando a sua chave

```bash
gpg --quick-generate-key "Nome Sobrenome <seu-email@exemplo.com>" ed25519 sign 1y
```

O que cada parte significa:

| Parte                       | Significado                                               |
|-----------------------------|-----------------------------------------------------------|
| `"Nome Sobrenome <e-mail>"` | a identidade da chave                                     |
| `ed25519`                   | algoritmo moderno, rápido e seguro                        |
| `sign`                      | a chave serve para __assinar__ (é o que o FaTech precisa) |
| `1y`                        | validade de 1 ano (`6m` = seis meses, `2y` = dois anos)   |

O programa pede a sua passphrase em uma janela ou no terminal. Ao final, mostra   
o fingerprint da chave.  

__Cuidados na escolha dos dados__  

- __Nome:__ use o nome real, como consta nos seus documentos, porque o objetivo   
  é documentar quem fez cada contribuição. Por compatibilidade, __evite acentos__  
  no nome; se o seu tiver, escreva sem eles (por exemplo, `Joao`) e use sempre   
  a mesma grafia no projeto.  
- __E-mail:__ use o mesmo e-mail que você usa nos commits e que está verificado  
  na sua conta do GitHub. É isso que faz o GitHub mostrar o selo "Verified".  
- __Validade:__ o FaTech pede que a chave __tenha prazo__. Uma chave abandonada  
  ou  perdida  deixa  de  valer  sozinha, e você renova enquanto estiver ativo  
  (seção 11).  
- __Passphrase:__  uma  frase  longa,  que  só  você  conhece. Guardá-la em um   
  gerenciador de senhas é uma boa ideia.  

Para listar as suas chaves:  

```bash
gpg --list-keys --keyid-format long
```

---

## 4. Fingerprint: como identificar a sua chave

```bash
gpg --fingerprint seu-email@exemplo.com
```

A saída mostra algo como:  

```text
pub   ed25519 2026-12-07 [SC] [expires: 2027-12-07]
      A1B2 C3D4 E5F6 A7B8 C9D0  E1F2 A3B4 C5D6 E7F8 A9B0
uid           [ultimate] Nome Sobrenome <seu-email@exemplo.com>
```

A linha com os __dez grupos de quatro caracteres__ (40 no total, separados em dois  
blocos de cinco grupos) é o seu __fingerprint__. Ele inteiro é o identificador da  
chave. Daqui em diante, quando este guia disser `FINGERPRINT`, é essa sequência  
completa, sem os espaços.  

> __Use sempre o fingerprint completo.__ Os identificadores curtos  são  só  o  
> final do fingerprint e podem ser falsificados: o __ID curto__ são os últimos 8  
> caracteres  (os  dois últimos grupos) e o __ID longo__ são os últimos 16 (os  
> quatro últimos grupos). Não use nenhum dos dois para comparar chaves.  
> Compare os 40 caracteres.  

---

## 5. Certificado de revogação

Crie-o  __agora__,  logo  depois  de  criar  a  chave,  e  não quando precisar.  

```bash
gpg --output revoga-FINGERPRINT.asc --gen-revoke FINGERPRINT
```

O  GPG  pergunta  o  motivo.  Para  este  certificado  de  emergência, escolha  
__1 (a chave foi comprometida)__, e  use  uma  descrição  como "certificado de  
emergência". O motivo fica gravado no certificado e não pode ser alterado depois.  

__Onde guardar__

- Em um __pendrive__ (de preferência criptografado) e/ou __impresso em papel__,  
  em local diferente de onde está a sua chave privada.  
- __Fora do computador__, porque quem tem o certificado pode revogar a sua chave  
  (mas  não  assinar em seu nome). Por isso, não o deixe solto no disco nem em  
  repositórios.  
- Entregue  __uma cópia fechada__  (por  exemplo,  em  envelope   ou   arquivo  
  criptografado)  ao  mantenedor-responsável  do  projeto.  Se  você  perder a   
  passphrase ou a chave, ele consegue revogá-la.  

Se um dia precisar usá-lo, veja a seção 12.

---

## 6. Backup da chave privada

```bash
gpg --armor --export-secret-keys FINGERPRINT > backup-privada.asc
```

Tenha cuidado com este comando:  
o arquivo gerado __é a sua identidade__. Regras:  

1. Salve-o __somente__  em mídia offline e protegida (pendrive criptografado).  
2. __Nunca__ envie para repositórios, e-mail, nuvem, chats ou ferramentas de IA.  
3. Apague o arquivo do disco depois de copiá-lo: `shred -u backup-privada.asc`.  

A perda da chave privada é como  perder a chave de um cofre: você não consegue  
mais  assinar  com  ela.  Com  o  backup  e   o   certificado   de   revogação   
guardados, você tem como se recuperar em qualquer cenário.  

---

## 7. Publicando a chave pública no projeto

```bash
gpg --armor --export FINGERPRINT > nome-sobrenome.asc
```

Para entrar na lista de mantenedores:  

1. Abra um _pull request_ adicionando o arquivo em `mantenedores/` do  
   repositório.  
2. No mesmo PR,  acrescente  uma  linha  ao `MANTENEDORES.md`, com nome, time,  
   fingerprint e data de início.  
3. O   mantenedor-chefe   confere   o   seu   nome   e   o   seu   fingerprint  
   __por um segundo canal__ (pessoalmente, de preferência) antes de aceitar. É   
   essa conferência que dá valor à lista.  
4. Opcionalmente, envie a chave para um servidor público de chaves:  
   `gpg --keyserver hkps://keys.openpgp.org --send-keys FINGERPRINT`.  
   O repositório já é o canal oficial do projeto; o servidor é um complemento.  

---

## 8. Assinando commits e tags

Configure o Git uma vez:  

```bash
git config --global user.name  "Nome Sobrenome"
git config --global user.email "seu-email@exemplo.com"
git config --global user.signingkey FINGERPRINT
git config --global commit.gpgsign true
git config --global tag.gpgsign true
echo 'export GPG_TTY=$(tty)' >> ~/.bashrc
```

O `GPG_TTY` evita um erro comum ("inappropriate ioctl for device") na hora de  
digitar a passphrase.  

Para  o  GitHub  reconhecer  a  assinatura,  cadastre  a sua chave pública nas  
configurações  da  conta  (seção de chaves SSH e GPG), colando o resultado de:  

```bash
gpg --armor --export FINGERPRINT
```

Depois,  faça  os commits normalmente. O `Signed-off-by` (da política de IA do  
projeto) e a  assinatura são coisas diferentes: o primeiro é uma declaração em  
texto, e a segunda é uma prova criptográfica.  

```bash
git commit -s -m "Atualiza o pacote de branding"
git log --show-signature -1        # confere a assinatura do último commit
```

> Se o  GPG  for um obstáculo no seu caso, o Git também aceita assinar commits   
> com __chave SSH__. Para pacotes e arquivos, a chave GPG continua necessária.  

---

## 9. Assinando e verificando arquivos e pacotes

__Assinar__:  

```bash
# assinatura separada, em um arquivo .asc (a mais usada para arquivos e ISOs)
gpg --armor --detach-sign arquivo.deb

# texto legível com a assinatura embutida (bom para listas de checksums)
gpg --clearsign SHA256SUMS
```

__Verificar__:  

```bash
gpg --import mantenedores/nome-sobrenome.asc       # uma vez
gpg --verify arquivo.deb.asc arquivo.deb
gpg --verify SHA256SUMS.asc
```

Se aparecer "Good signature" (assinatura correta), o conteúdo não foi alterado  
e foi assinado por aquela chave. Se aparecer "BAD signature", ou o arquivo foi  
alterado ou a chave não confere.  

> __Atenção:__ "Good signature"  só  diz que a assinatura bate com a chave que  
> você importou. Para  ter certeza de __quem__ é o dono, compare o fingerprint  
> que o `gpg --verify` mostra.  

__Pacotes `.deb`:__ quando  o  FaTech  passar a distribuir pacotes próprios, a  
convenção  do  Debian é assinar os arquivos `.dsc` e `.changes` do envio com o  
`debsign`  (do pacote `devscripts`),  além  de  registrar  o seu nome no campo  
`Maintainer`  e  no `debian/changelog`.  Este guia será atualizado com o fluxo  
completo quando esse repositório existir.  

---

## 10. Assinando a chave de outra pessoa

Assinar  a  chave  de  alguém é afirmar que aquela chave pertence mesmo àquela  
pessoa, e é uma responsabilidade séria. As regras são firmes:  

- __Só assine depois de encontrar a pessoa pessoalmente__ e conferir o nome em  
  um documento oficial com foto, mesmo que você a conheça há anos.  
- __Compare o fingerprint__ da chave com o que ela entregou em mãos (um cartão  
  ou papel impresso com nome, e-mail e fingerprint).  
- __Nunca assine__ com base em e-mail, telefone, chat ou "porque o fulano pediu".  

Se tudo conferir:  

```bash
gpg --fingerprint FINGERPRINT-DA-OUTRA-PESSOA
gpg --sign-key FINGERPRINT-DA-OUTRA-PESSOA
```

Em  seguida,  exporte  a  chave assinada e entregue ao dono, que a importa e a  
publica.  

No  FaTech,  o registro oficial de mantenedores é o `MANTENEDORES.md`; assinar  
chaves entre vocês é opcional, mas segue as mesmas regras.  

---

## 11. Renovando a validade

Antes de a chave expirar (e enquanto você estiver ativo no projeto):  

```bash
gpg --quick-set-expire FINGERPRINT 1y
gpg --armor --export FINGERPRINT > nome-sobrenome.asc
```

Depois,  abra  um  PR  atualizando  o  arquivo  em `mantenedores/` e a data no  
`MANTENEDORES.md`. Quem verificar assinaturas passa a ver a nova validade.  

---

## 12. Saindo do projeto e situações de emergência

__Você está saindo do projeto (formatura, mudança de rumo)__  

Revogue a chave com o motivo __"a chave não é mais usada"__. Assim, tudo o que  
você assinou antes continua válido, e o histórico de quem fez o quê se preserva:  

```bash
gpg --output revoga-aposentada.asc --gen-revoke FINGERPRINT   # escolha o motivo 3
gpg --import revoga-aposentada.asc
gpg --armor --export FINGERPRINT > nome-sobrenome.asc
```

Abra um PR com a chave já revogada e a data de saída no `MANTENEDORES.md`.  

__A chave foi comprometida (roubo, vazamento, perda do computador)__  

1. Importe o certificado de emergência: `gpg --import revoga-FINGERPRINT.asc`.  
   Confira com `gpg --list-keys` (deve aparecer `[revoked]`).  
2. Exporte a chave já revogada e envie por PR __imediatamente__. Se usou servidor  
   de chaves, envie a revogação para lá também.  
3. Avise  o  mantenedor-responsável.  Como   o   motivo   é   "comprometida",   
   as assinaturas feitas por essa chave deixam de ser confiáveis, e ele decide   
   o que revisar.  
4. Crie uma chave nova (seção 3) e refaça o cadastro.  

__Perdi a passphrase ou a chave privada__  

Use o certificado de revogação, que não precisa da passphrase para ser importado.  
Se você também perdeu o certificado, peça ao mantenedor-chefe a cópia fechada  
(seção 5).  

---

## 13. Boas práticas

- __Nunca__  compartilhe  a chave privada nem a passphrase, e nunca as envie a  
  ferramentas  de IA (isso também é regra da política de uso de IA do FaTech).  
- Guarde o certificado de revogação __separado__ da chave privada.  
- Defina uma validade e renove antes de vencer.  
- Compare sempre o __fingerprint completo__, não só o final.  
- Antes de uma assinatura "de verdade", __ensaie__ com uma chave de teste:  

```bash
export GNUPGHOME="$(mktemp -d)"
gpg --quick-generate-key "Teste <teste@exemplo.com>" ed25519 sign 1d
echo "oi" > teste.txt
gpg --clearsign teste.txt && gpg --verify teste.txt.asc
unset GNUPGHOME
```

---

## Referência rápida

| Quero...                       | Comando                                                    |
|--------------------------------|------------------------------------------------------------|
| criar uma chave                | `gpg --quick-generate-key "Nome <e-mail>" ed25519 sign 1y` |
| listar as minhas chaves        | `gpg --list-keys --keyid-format long`                      |
| ver o fingerprint              | `gpg --fingerprint FINGERPRINT`                            |
| exportar a pública             | `gpg --armor --export FINGERPRINT > nome.asc`              |
| importar a chave de alguém     | `gpg --import nome.asc`                                    |
| assinar um arquivo             | `gpg --armor --detach-sign arquivo`                        |
| assinar um texto               | `gpg --clearsign arquivo.txt`                              |
| verificar uma assinatura       | `gpg --verify arquivo.asc arquivo`                         |
| gerar certificado de revogação | `gpg --output revoga.asc --gen-revoke FINGERPRINT`         |
| revogar                        | `gpg --import revoga.asc`                                  |
| renovar a validade             | `gpg --quick-set-expire FINGERPRINT 1y`                    |
| mudar a passphrase             | `gpg --edit-key FINGERPRINT` e depois `passwd`             |


