# Política de uso de IA no FaTech

O uso de assistentes de inteligência artificial (IAs) é permitido no FaTech, em  
qualquer área do projeto e por qualquer pessoa. O próprio mantenedor as utiliza.  
O que importa não é a  ferramenta,  e sim se quem contribui entende e responde  
pelo que envia.  

## Princípio

Quem envia uma  contribuição é responsável por ela, seja qual for a forma como  
foi  produzida.  A  IA é uma assistente: a autoria e a responsabilidade são de  
quem contribui.  

## O que é permitido

- Tirar dúvidas e pedir explicações de conceitos.  
- Gerar rascunhos de código, documentação e traduções.  
- Revisar textos e sugerir melhorias.  
- Usar o resultado como ponto de partida, desde que ele seja revisado, testado  
  e compreendido por quem contribui.  

## O que se espera de quem contribui

1. __Entender o que envia.__ Antes  de  enviar, você deve conseguir explicar o   
   que a alteração faz, por que foi feita daquela forma e quais riscos ela traz.   
   Se não consegue, ainda não é hora de enviar: peça ajuda ao seu sponsor ou ao  
   time responsável.  
2. __Testar.__ O fato de uma IA ter gerado algo não garante que funcione. Teste  
   o resultado antes de contribuir.  
3. __Declarar o uso.__ Quando  uma  IA  tiver  contribuído de forma relevante,  
   registre  a ferramenta e a versão (veja "Registro nos commits"). Declarar o  
   uso não prejudica a avaliação da contribuição.  
4. __Verificar as licenças.__ IAs  podem  reproduzir  trechos  protegidos  por  
   licenças  incompatíveis com as do projeto. Você responde por garantir que o  
   que envia pode ser distribuído com o FaTech.  
5. __Proteger informações sensíveis.__ Não  envie  a ferramentas de IA senhas,  
   chaves, dados pessoais ou informações não públicas do projeto.  

## Registro nos commits

Os commits do FaTech registram  quem assina, quem revisa e o que foi assistido  
por IA, por meio de linhas no final da mensagem:  

- `Signed-off-by:  Nome  <e-mail>`:  quem  envia  a contribuição declara que a   
  compreende,  que  pode  distribuí- la com o FaTech e que responde por ela. O  
  comando `git commit -s` acrescenta a linha automaticamente.  
- `Reviewed-by:  Nome  <e-mail>`:  o  sponsor  ou  o  mantenedor que revisou e  
  compreendeu  a  contribuição  de outra pessoa. Quem escreveu a alteração não  
  registra a própria revisão: ela já responde pela contribuição com o  
  `Signed-off-by`.  
- `Assisted-by: ferramenta e versão`: uma IA contribuiu de forma relevante, por  
  exemplo `Assisted-by: Claude Sonnet 5.5`.  

Exemplo:  

    Atualiza o pacote de branding para o RC 1  

    Corrige o caminho do logo no Calamares.  

    Assisted-by: Claude Sonnet 5.5  
    Signed-off-by: Fulano de Tal <fulano@exemplo.com>  
    Reviewed-by: Beltrano de Tal <beltrano@exemplo.com>  

`Signed-off-by` e `Reviewed-by` só podem ser usados por pessoas.  Uma IA nunca  
assina  nem  revisa  em  nome  de  alguém, e quem usa esses registros assume a  
responsabilidade correspondente.  

## O que não é aceito

- Contribuições que o autor não consegue explicar quando solicitado.  
- Envio em massa de conteúdo gerado sem revisão.  
- Alterações em scripts de build, empacotamento, instalador ou qualquer código  
  executado com privilégios de administrador sem revisão cuidadosa. Essas áreas  
  passam por revisão adicional do Quality & Security Team.  
- Uso de agentes automatizados que  atuem  em nome de uma pessoa nos canais do  
  projeto (issues, e-mails, discussões) sem revisão humana.  

IAs não  podem  ser sponsors, mantenedoras ou membros de times. As decisões de  
aceitar ou recusar contribuições são sempre humanas.  

## Revisão e explicações

Sponsors  e  mantenedores  podem pedir explicações sobre qualquer parte de uma  
contribuição, e só registram o `Reviewed-by` depois de compreendê-la. Isso não  
é  uma  acusação:  faz  parte  do  aprendizado e da manutenção do projeto. Uma  
contribuição que não possa ser explicada pode ser recusada ou revertida, mesmo  
que funcione, e pode ser reenviada depois que for estudada e compreendida.  

## Aprendizado

O FaTech é um projeto  acadêmico, e o objetivo é aprender. Esta política trata  
apenas das  contribuições  ao projeto e não substitui as regras de integridade  
acadêmica da sua instituição em trabalhos de disciplina.  

## Dúvidas

Dúvidas sobre esta política podem ser enviadas para:

https://github.com/hexadecimaximus/fatech-linux/issues
