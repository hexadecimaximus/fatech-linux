# Instalação de aplicativos adicionais

Este diretório contém scripts para instalação de aplicativos que não fazem parte   
da instalação padrão do FaTech Linux.  

Os scripts  permitem  instalar  aplicações a partir de seus canais oficiais de   
distribuição, sem incluir seus pacotes ou instaladores diretamente na imagem ISO.  

## Como utilizar

Antes de executar um script, conceda permissão de execução:  

```bash
chmod +x nome-do-script.sh
```

Em seguida, execute-o com privilégios administrativos:  

```bash
sudo ./nome-do-script.sh
```

A instalação dos aplicativos requer conexão com a Internet. Durante o processo,   
podem ser solicitadas confirmações ou informações adicionais.  

## Aplicativos disponíveis

### Visual Studio Code

Editor  de  código- fonte  desenvolvido pela Microsoft, com suporte a diversas   
linguagens de programação, extensões e ferramentas de desenvolvimento.  

[Site oficial:](https://code.visualstudio.com/)  

### DBeaver Community

Cliente  universal de  bancos  de dados,  gratuito e de código aberto. Permite   
conectar,  consultar e administrar diferentes sistemas gerenciadores de bancos   
de dados (SGBDs), utilizando interfaces gráficas e SQL.  

[Site oficial:](https://dbeaver.io/)  

### JupyterLab 
ambiente interativo para desenvolvimento em Python, análise de dados, execução   
de notebooks e visualização de resultados.  

[Site oficial:](https://jupyter.org/install)  

## Observações

- A instalação dos aplicativos é opcional.  
- Os scripts utilizam canais oficiais de distribuição sempre que disponíveis.  
- A disponibilidade dos instaladores depende dos respectivos fornecedores.  
- Aplicativos  de  terceiros  possuem  licenciamento,  suporte e  políticas de   
atualização próprios.  
- A inclusão  de novos  instaladores  deve considerar sua relevância acadêmica   
para o FaTech Linux.  

## Contribuições

Sugestões,  correções e novos scripts podem ser encaminhados ao projeto FaTech   
Linux em:  
https://github.com/hexadecimaximus/fatech-linux/issues/3  

Os scripts devem ser simples, documentados e  contribuir para as atividades de   
ensino e aprendizagem.  
