# LXC — Comandos básicos

Este  guia  apresenta  os  comandos  básicos  para  administrar containers LXC   
unprivileged no FaTech Linux.  

Os containers são administrados pelo próprio usuário, sem necessidade de `sudo`   
nas operações cotidianas.  

## 1. Criar um container

Exemplo: criar um container Debian 13 (Trixie).  

```bash
lxc-create -n deb13 -t download -- \
    -d debian -r trixie -a amd64
```

## 2. Iniciar um container

```bash
lxc-start -n deb13
```

## 3. Consultar o estado do container

```bash
lxc-info -n deb13
```

## 4. Listar containers

```bash
lxc-ls -f
```

## 5. Acessar um container

__Atenção:__ ao utilizar `lxc-attach`, limpe as variáveis de ambiente herdadas   
do  host.  Algumas ferramentas  podem  apresentar falhas quando executadas com   
variáveis incompatíveis com o ambiente do container.  

Para preservar a identificação do terminal, utilize também  
`--keep-var TERM`.

Exemplo de acesso como usuário comum (UID/GID 1000):  

```bash
lxc-attach -n deb13 --clear-env --keep-var TERM \
    -u 1000 -g 1000 -- /bin/bash -l
```

- `--clear-env`: limpa as variáveis de ambiente herdadas do host.  
- `--keep-var TERM`: preserva a variável de identificação do terminal.  
- `-u 1000`: define o UID dentro do container.  
- `-g 1000`: define o GID dentro do container.  
- `/bin/bash -l`: inicia o Bash como shell de login.  

Os valores  de  UID e GID  devem corresponder a um usuário existente dentro do   
container.  

## 6. Sair do container

```bash
exit
```

## 7. Parar um container

```bash
lxc-stop -n deb13
```

## 8. Remover um container

```bash
lxc-destroy -n deb13
```

__Atenção:__ a remoção destrói o container e seus dados.  

---

## Observações

- Os  comandos  de  administração  apresentados  são  executados  pelo usuário   
proprietário do container, sem `sudo`.  
- O container precisa estar em execução para utilizar `lxc-attach`.  
- Cada container possui seu próprio sistema de arquivos e ambiente.  
- Os  exemplos  utilizam  o  nome  `deb13`; substitua-o pelo nome do container   
desejado.  

