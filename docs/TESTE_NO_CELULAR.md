# Testando no celular

## 1. Colocar o app no celular

**Opção A — APK pronto (mais fácil):** baixe `coletor-plantas.apk` em *Releases* (ou em *Actions › Artifacts*) e instale. Permita “instalar apps desta fonte” quando o Android pedir.

**Opção B — pelo PC com Flutter:**

1. No celular: *Configurações › Sobre o telefone* › toque 7 vezes em **Número da versão** para liberar as *Opções do desenvolvedor*. Depois ative **Depuração USB**.
2. Ligue o cabo e aceite a pergunta “Permitir depuração USB?”.
3. No PC, na pasta do projeto:
   ```bash
   ./preparar_android.sh     # só na primeira vez (Windows: preparar_android.bat)
   flutter devices           # o celular deve aparecer
   flutter run               # instala e abre o app
   ```
   Para instalar a versão final (mais rápida): `flutter run --release` ou `flutter build apk --release` e copie o APK.

## 2. Checklist de testes

Marque cada item:

**Permissões**
- [ ] Na primeira abertura aparece a tela de permissões.
- [ ] Câmera: aparece o diálogo do Android e o item fica com ✓.
- [ ] Arquivos (Android 11+): abre a tela *Acesso a todos os arquivos*; ao ligar a chave e voltar, o item fica com ✓.
- [ ] Localização: diálogo do Android; escolha *Durante o uso do app*.
- [ ] *Continuar* só fica habilitado com Câmera e Arquivos liberados.

**Novo indivíduo**
- [ ] O código sugerido é `IND_001` (ou o próximo livre).
- [ ] O cartão de GPS mostra “Buscando sinal…” e depois a precisão em metros (verde ≤ 10 m).
- [ ] Com o GPS do celular **desligado**: aparece o aviso e dá para criar mesmo assim (confirmação “Criar sem GPS”).

**Câmera**
- [ ] O preview aparece em cima e os 5 botões embaixo.
- [ ] Cada toque num botão: vibra, mostra “✓ Folha: 1 · IND_001_folha_001.jpg” e o contador do botão aumenta.
- [ ] Tocar no preview mostra um círculo amarelo e foca naquele ponto.
- [ ] Flash alterna desligado → automático → ligado.
- [ ] Sair para a tela inicial do Android e voltar: a câmera volta a funcionar.
- [ ] Tire uma foto com o celular **deitado** (paisagem): no PC ela deve aparecer na orientação certa.

**Lista, edição e exclusão**
- [ ] De volta à lista, o cartão mostra nº de fotos e data.
- [ ] O ícone 📷 do cartão abre a câmera direto e a numeração continua (ex.: `folha_002`).
- [ ] Tela do indivíduo: *Editar* muda apelido/espécie e a lista reflete a mudança.
- [ ] *Atualizar GPS* grava a nova posição.
- [ ] Tocar numa miniatura › *Apagar* › confirmar: a foto some da tela e da pasta.
- [ ] Excluir indivíduo: crie um indivíduo de teste e tire 2 fotos. Deslize o item para a esquerda (ou segure o dedo nele, ou use a lixeira na tela do indivíduo). A confirmação diz “Excluir IND_xxx (apelido) e suas 2 fotos? Isso não pode ser desfeito.”; *Cancelar* não muda nada; *Excluir* (vermelho) remove o item e mostra “Indivíduo excluído”.
- [ ] Depois de excluir: a pasta `IND_xxx` sumiu no PC e o álbum sumiu da galeria; o CSV exportado não tem linhas dele; o próximo indivíduo criado recebe o código seguinte (não reaproveita o excluído).

**Exportação e PC**
- [ ] ⬇ na lista gera o CSV e mostra quantas fotos foram exportadas.
- [ ] *Compartilhar* abre o menu do Android (WhatsApp, Drive, e-mail…).
- [ ] No PC (cabo USB › *Transferência de arquivos*): `Armazenamento interno/Pictures/dataset_plantas` tem as pastas `IND_xxx`, as fotos e o CSV.

**Galeria**
- [ ] Tire uma foto e abra a galeria: ela aparece no álbum `IND_xxx` (dentro de `Pictures/dataset_plantas`), e **não** no álbum Câmera. No PC, `DCIM/Camera` não tem foto nova.
- [ ] Atualização de uma versão antiga: na primeira abertura aparece “Fotos migradas” com o número de fotos; a pasta `Armazenamento interno/dataset_plantas` some e tudo está em `Pictures/dataset_plantas`.
- [ ] As fotos têm entre ~1 e 2 MB e o CSV abre no LibreOffice/Excel/Pandas.

**Robustez**
- [ ] Desinstale e reinstale o app: depois de dar as permissões, os indivíduos e fotos continuam na lista.
- [ ] Apague uma foto pelo PC e puxe a lista para baixo: a contagem diminui.

## 3. Problemas comuns

| Problema | Solução |
|---|---|
| A pasta não aparece no PC | Na notificação do Android, troque “Somente carregar” por **Transferência de arquivos**. Desconecte e conecte o cabo. No Windows, aperte F5 na pasta. |
| Fotos novas não aparecem no PC | O Windows guarda cache do MTP: desconecte e conecte o cabo de novo. |
| GPS demora ou fica “fraco” | Vá para céu aberto, longe de copas densas e prédios. Deixe a tela aberta 20–30 s: a precisão melhora sozinha. Ative “Localização de alta precisão” no Android. |
| “Permissão bloqueada” | O app oferece abrir as configurações; libere a permissão manualmente e volte. |
| Câmera preta | Feche outros apps que usam a câmera e toque em *Tentar de novo*. |
| CSV com acentos estranhos no Excel | No Excel use *Dados › De Texto/CSV* e escolha UTF-8. No LibreOffice e no Pandas abre direto. |
| `flutter run` não acha o celular | `flutter doctor`, troque o cabo (alguns só carregam) e aceite a depuração USB no celular. |
| Erro de Gradle/NDK ao compilar | Rode `flutter clean`, depois `./preparar_android.sh` e `flutter run` de novo. Confira `flutter doctor --android-licenses`. |
