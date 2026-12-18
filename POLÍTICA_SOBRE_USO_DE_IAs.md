# Política sobre o uso de Inteligência Artificial no FaTech

O uso de assistentes de inteligência artificial (IAs) é permitido no FaTech, em qualquer área do projeto e por qualquer pessoa. O próprio mantenedor utiliza essas ferramentas.

O que importa não é a ferramenta utilizada, mas se quem contribui compreende e responde pelo que envia.

## 1. Princípio

Quem envia uma contribuição é responsável por ela, independentemente da forma como foi produzida.

A IA é uma ferramenta de assistência: a autoria e a responsabilidade pela contribuição são de quem a envia.

## 2. O que é permitido

É permitido utilizar ferramentas de IA para:

- Tirar dúvidas e pedir explicações sobre conceitos.
- Gerar rascunhos de código, documentação e traduções.
- Revisar textos e sugerir melhorias.
- Analisar problemas e sugerir soluções.
- Auxiliar na identificação e correção de erros.
- Elaborar propostas e sugestões para o projeto.
- Utilizar os resultados como ponto de partida, desde que sejam revisados, testados e compreendidos por quem contribui.

## 3. O que se espera de quem contribui

1. **Entender o que envia.** Antes de enviar uma contribuição, você deve conseguir explicar o que a alteração faz, por que foi feita daquela forma e quais riscos ela apresenta. Se não consegue, ainda não é hora de enviar: peça ajuda ao seu sponsor ou ao time responsável.

2. **Testar.** O fato de uma IA ter gerado determinado conteúdo não garante que ele funcione. Teste o resultado antes de contribuir.

3. **Declarar o uso.** Quando uma IA tiver contribuído de forma relevante, registre a ferramenta e sua versão, conforme as orientações das seções seguintes. Declarar o uso de IA não prejudica a avaliação da contribuição.

4. **Verificar as licenças.** Ferramentas de IA podem reproduzir trechos protegidos por licenças incompatíveis com as do projeto. Quem contribui é responsável por garantir que o conteúdo enviado possa ser distribuído com o FaTech.

5. **Proteger informações sensíveis.** Não envie a ferramentas de IA senhas, chaves, dados pessoais ou informações não públicas do projeto.

## 4. Registro nos commits

Os commits do FaTech registram quem assina, quem revisa e o que foi assistido por IA, por meio de linhas ao final da mensagem:

- `Signed-off-by: Nome <e-mail>`: identifica quem envia a contribuição e declara que a compreende, que pode distribuí-la com o FaTech e que assume a responsabilidade por ela. O comando `git commit -s` acrescenta essa linha automaticamente.

- `Reviewed-by: Nome <e-mail>`: identifica o sponsor ou mantenedor que revisou e compreendeu a contribuição de outra pessoa. Quem escreveu a alteração não registra a própria revisão: já responde pela contribuição por meio do `Signed-off-by`.

- `Assisted-by: ferramenta e versão`: registra que uma IA contribuiu de forma relevante para a elaboração da contribuição. Exemplo: `Assisted-by: Claude Sonnet 5.5`.

**Exemplo:**

    Atualiza o pacote de branding para o RC 1

    Corrige o caminho do logo no Calamares.

    Assisted-by: Claude Sonnet 5.5
    Signed-off-by: Fulano de Tal <fulano@exemplo.com>
    Reviewed-by: Beltrano de Tal <beltrano@exemplo.com>

`Signed-off-by` e `Reviewed-by` só podem ser utilizados por pessoas. Uma IA nunca assina nem revisa em nome de alguém. Quem utiliza esses registros assume a responsabilidade correspondente.

## 5. Registro em issues e pull requests

Além dos commits, o uso de IA deve ser declarado em pull requests e, quando relevante, em issues técnicas.

Quando uma IA tiver contribuído de forma relevante para a elaboração de uma issue ou pull request, basta adicionar ao final de sua descrição:

    Assisted-by: ferramenta e versão

A declaração deve identificar a ferramenta utilizada e sua versão, seguindo o mesmo padrão adotado nos commits.

Não é necessário declarar o uso de IA quando sua participação se limitar a consultas triviais ou correções meramente ortográficas, sem contribuição relevante para o conteúdo apresentado.

A declaração de assistência não transfere à ferramenta a responsabilidade pelo conteúdo. Quem abre a issue ou envia o pull request continua responsável pelas informações e propostas apresentadas.

## 6. O que não é aceito

Não são aceitos:

- Contribuições cujo autor não consiga explicar o conteúdo quando solicitado.
- Envio em massa de conteúdo gerado por IA sem revisão.
- Alterações em scripts de build, empacotamento, instalador ou qualquer código executado com privilégios de administrador sem revisão cuidadosa. Essas áreas passam por revisão adicional do Quality & Security Team.
- Uso de agentes automatizados que atuem em nome de uma pessoa nos canais do projeto (issues, e-mails e discussões) sem revisão humana.

IAs não podem ser sponsors, mantenedoras ou membros de times. As decisões de aceitar ou recusar contribuições são sempre humanas.

## 7. Revisão e explicações

Sponsors e mantenedores podem solicitar explicações sobre qualquer parte de uma contribuição e só registram o `Reviewed-by` depois de compreendê-la.

Isso não constitui uma acusação: faz parte do aprendizado e da manutenção do projeto.

Uma contribuição que não possa ser explicada pode ser recusada ou revertida, mesmo que funcione, e poderá ser reenviada depois que seu autor a tiver estudado e compreendido.

## 8. Aprendizado e integridade acadêmica

O FaTech é um projeto acadêmico, e o aprendizado faz parte de seus objetivos.

Esta política regulamenta exclusivamente o uso de IA nas contribuições ao projeto. Ela não substitui as regras de integridade acadêmica das instituições de ensino em trabalhos de disciplinas, pesquisas, avaliações ou outras atividades acadêmicas.

Os participantes devem observar as normas de suas respectivas instituições quando utilizarem ferramentas de IA nessas atividades.

## 9. Dúvidas

Dúvidas sobre esta política podem ser encaminhadas por meio do sistema de issues do repositório oficial:

https://github.com/hexadecimaximus/fatech-linux/issues
