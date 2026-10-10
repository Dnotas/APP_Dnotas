# Teste manual — Marketplace

Pré-requisitos: NFE_MARKET com o branch `app-marketplace-ajustes` publicado; APNs (.p8) cadastrado no Firebase; capability Push no Xcode; aparelho Android 13+ e iPhone reais.

1. Login com um CNPJ que tem empresa no NFE_MARKET → aba Marketplace abre por padrão, lista “Pendentes” carrega (esqueleto → cartões).
2. Login com CNPJ sem empresa no NFE_MARKET → “Recurso ainda não disponível para sua conta”; botão abre o Chat.
3. Aprovar um pedido → vibra, some da lista; no portal web ele aparece como aprovado.
4. Reprovar → pede confirmação; some da lista.
5. Modo avião → Aprovar → cartão volta e aparece aviso.
6. Segurar um cartão → seleção; marcar 2 → “Aprovar selecionados” → somem; chegam até 2 notificações: a de “aprovado” e o resumo do lote.
7. Aba Emitidas → tocar numa nota → “Etiqueta + DANFE (10x15)” → abre compartilhar → imprimir/salvar.
8. “Só DANFE” e “XML” idem.
9. Nota com “Escolha o serviço” → lista PAC/SEDEX com preço/prazo → “Gerar etiqueta” → PDF; ao voltar o selo vira “Etiqueta pronta”.
10. Push “Etiqueta pronta” com app **fechado** → tocar → app abre na nota com o menu de downloads.
11. Push “Escolha o serviço” com app em **segundo plano** → abre direto o seletor.
12. Cliente com filiais: push de uma filial diferente da selecionada → app troca a filial e abre a nota.
13. Período: trocar para 7 e 90 dias nas duas abas.
14. Sair da conta → nenhum push chega mais nesse aparelho para aquele CNPJ.

## Antes de testar

- **NFE_MARKET:** publicar o branch `app-marketplace-ajustes` antes dos testes.
- **iOS:** no Xcode, em Signing & Capabilities → Push Notifications. O arquivo `Runner.entitlements` já existe com `aps-environment=development`; o Xcode troca para `production` ao exportar. Enviar a chave APNs (.p8) ao Firebase.
- **Android:** gerar o APK numa máquina com Android Studio (`flutter build apk`). O minSdk agora é 24.
