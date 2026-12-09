## Versionamento - Como fazer
O  esquema  de versionamento do FaTech Linux foi concebido para identificar de   
maneira simples e inequívoca:

- a distribuição e versão Linux utilizada como base  
- o número da versão e revisão da imagem disponibilizada.  

Assim sendo, sugere-se que o versionamento das imagens ISO do FaTech Linux siga   
o seguinte padrão:  

`<fatech>-<versão>_<deb13>_<release>.iso`  

Considerando que a distro base atual é Debian 13, o exemplo acima seria:  

`fatech-1.0.0_deb13_curupira.iso`*  

*Curupira  é  o nome de  um personagem folclórico, os releases são baseados em   
nomes de personagens folclóricos, seja do Brasil ou de outros países.  
Via de regra, os nomes de releases não devem se repetir.  

A mudança do ano de lançamento não interfere no versionamento. A versão somente   
será reiniciada em 1.0.0 quando houver mudança da distribuição-base.  
Exemplo:  

`fatech-1.2.3_deb13_curupira.iso`  

Se a distribuição base se tornar Debian 14, deverá ser alterado para:  

`fatech-1.0.0_deb14_outroPersonagemFolclórico.iso`  
