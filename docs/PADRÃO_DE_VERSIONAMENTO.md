## Versionamento - Como fazer
O esquema de versionamento do FaTech Linux foi concebido para identificar de maneira simples 
e inequívoca:

- a distribuição Linux utilizada como base;
- a versão da distribuição-base;
- o semestre e o ano de lançamento da ISO;
- o número da revisão da imagem disponibilizada.

Assim sendo, sugere-se que o versionamento das imagens ISO do FaTech Linux siga o seguinte 
padrão:
`<nome-distribuição-base>-<versão-distro-base>-AA_BBBB-C-fatech.iso`

na qual:
- nome-distro-base: é o nome da distribuição Linux que foi usada como base para a criação
do FaTech Linux. 

- versão-distribuição-base: é a versão da distribuição Linux utilizada como base para a
criação do FaTech Linux.

- AA: remete ao semestre no qual uma versão do FaTech Linux está sendo lançada. Como o ano 
letivo possui dois semestres, os valores possíveis para AA são 01 ou 02.

- BBBB: remete ao ano que uma versão do FaTech Linux está sendo lançada, que pode não
coincidir com o ano de lançamento da distribuição-base. O ano deve ser separado do semestre 
via _underscore_, pois i) fica mais fácil de identificar visualmente, e ii) ambos representam 
informações temporais relacionadas ao lançamento da imagem ISO.

- C: remete ao número de revisão da imagem ISO produzida. Toda alteração que implique a 
geração de uma nova imagem ISO oficial do FaTech Linux deve incrementar este número em uma 
unidade.

[!NOTE]
O número de revisão está associado à versão da distribuição-base utilizada e ao ano de 
lançamento da imagem ISO.

Sempre que houver alteração do ano de lançamento do FaTech Linux ou da versão da 
distribuição-base utilizada, o número de revisão deverá ser reiniciado para 1.

Alterações no semestre letivo não implicam o reinício do número de revisão.

O ano de lançamento do FaTech Linux é independente do ano de lançamento da distribuição-base 
utilizada.

Exemplo:
kubuntu-26.04-02_2026-1-fatech.iso
